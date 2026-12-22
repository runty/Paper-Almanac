import QuartzCore
import MetalKit
import OSLog

/// One grip per gesture, shared by the renderer and the release decision.
/// Reduce Motion and a missing Metal device use exactly the same perforation.
@MainActor final class PaperGrip {
    let sheetNumber: Int
    private(set) var pull: PaperPull
    private var lastTick: CFTimeInterval = 0
    private var sounded: Int

    init(at point: CGPoint, sheetNumber: Int, seam: PaperSeam) {
        self.sheetNumber = sheetNumber
        let material = PaperHang(seam).materialPoint(point)
        pull = PaperPull(at: material, seed: tearSeed(for: sheetNumber), seam: seam)
        sounded = seam.broken
        Haptics.prepare()
        TearSound.shared.prepare()
    }

    func move(_ translation: CGSize) {
        pull.move(translation)
        let seam = pull.seam
        let count = seam.broken - sounded
        guard count > 0 else { return }
        let now = CACurrentMediaTime()
        if seam.detached {
            Haptics.rip()
            TearSound.shared.playRip()
        } else if now - lastTick >= 0.043 && (sounded == 0 || count >= 3) {
            let speed = min(1, Float(count)/10)
            Haptics.tick(intensity: CGFloat(0.26 + 0.44 * speed))
            TearSound.shared.playCrackle(intensity: 0.15 + 0.62 * speed)
        } else { return }
        sounded = seam.broken
        lastTick = now
    }
}

private struct PaperFrame {
    var viewport: SIMD4<Float>
    var page: SIMD4<Float>
    var grid: SIMD4<UInt32>
    var light: SIMD4<Float>
    var stock: SIMD4<Float>
    var header: SIMD4<Float>
    var torn = SIMD2<Float>.zero
    var contact = PaperLighting.contact
    var ambient = PaperLighting.movingAmbient
}

private enum PaperMetalError: Error { case unavailable }

@MainActor private final class PaperPipelines {
    static let shared: PaperPipelines? = {
        do { return try PaperPipelines() } catch {
            Logger().error("Paper pipeline initialization failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }()
    let device: MTLDevice
    let queue: MTLCommandQueue
    let shadow, receiver, render: MTLRenderPipelineState
    let depth: MTLDepthStencilState
    let indices: MTLBuffer
    let indexCount: Int
    let subdivisions: (x: Int, y: Int) = (10, 3)
    var width: Int { (PaperDynamics.columns - 1) * subdivisions.x + 1 }

    private init() throws {
        guard let gpu = MTLCreateSystemDefaultDevice(), let queue = gpu.makeCommandQueue(),
              let library = gpu.makeDefaultLibrary() else { throw PaperMetalError.unavailable }
        self.device = gpu
        self.queue = queue
        func pipeline(_ vertex: String, _ fragment: String? = nil) throws -> MTLRenderPipelineState {
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: vertex)
            if let fragment {
                descriptor.fragmentFunction = library.makeFunction(name: fragment)
                descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
            }
            descriptor.depthAttachmentPixelFormat = .depth32Float
            return try gpu.makeRenderPipelineState(descriptor: descriptor)
        }
        shadow = try pipeline("paperVertex")
        receiver = try pipeline("receiverVertex", "receiverFragment")
        render = try pipeline("paperVertex", "paperFragment")
        let depthDescriptor = MTLDepthStencilDescriptor()
        depthDescriptor.depthCompareFunction = .lessEqual
        depthDescriptor.isDepthWriteEnabled = true
        guard let depth = gpu.makeDepthStencilState(descriptor: depthDescriptor) else { throw PaperMetalError.unavailable }
        self.depth = depth

        let w = (PaperDynamics.columns - 1) * subdivisions.x + 1
        var triangles = [UInt16]()
        for row in 0..<(PaperDynamics.rows - 1) * subdivisions.y {
            for col in 0..<w-1 {
                let p = UInt16(row*w + col), q = p + UInt16(w)
                triangles += [p,p+1,q, p+1,q+1,q]
            }
        }
        indexCount = triangles.count
        guard let buffer = gpu.makeBuffer(bytes: triangles, length: triangles.count * MemoryLayout<UInt16>.stride)
        else { throw PaperMetalError.unavailable }
        indices = buffer
    }
}

#if os(macOS)
private final class TransparentPaperView: MTKView {
    override var isOpaque: Bool { false }
}
#else
private typealias TransparentPaperView = MTKView
#endif

@MainActor final class MetalPaperScene: NSObject, MTKViewDelegate {
    private let metal: PaperPipelines
    private let grip: PaperGrip
    private let sheet: PaperDynamics
    private let edge: MTLBuffer
    private let ink, depths, header: MTLTexture
    private let buffers: [MTLBuffer]
    private var slot = 0
    private let available = DispatchSemaphore(value: 3)
    let view: MTKView
    private var dismissSurface: (() -> Void)?
    private var displayLink: CADisplayLink?
    #if os(macOS)
    private var fallback: Timer?
    private var lastRefresh: CFTimeInterval = 0
    #else
    private var lastSubmission: CFTimeInterval = 0

    // UIKit may be delivering drag events while the display link is stalled.
    // Drive a missed tick from input and retire an unresponsive surface so
    // it cannot cover the live SwiftUI page with its last frame.
    func refreshForTouch() -> Bool {
        let now = CACurrentMediaTime()
        if now - lastTime > 1.0 / 30 { tick() }
        return now - lastSubmission < 0.25
    }
    #endif
    private var frame: PaperFrame
    private var lastTime: CFTimeInterval = 0
    private var remainder: CFTimeInterval = 0
    private var endTime: CFTimeInterval?
    private var onSettled: (() -> Void)?

    static func prepare() { _ = PaperPipelines.shared }

    // ImageRenderer can return extended-range formats that MTKTextureLoader
    // cannot decode. Normalize once per grab into the shader's sRGB ink space.
    private static func printTexture(_ image: CGImage, device: MTLDevice) -> MTLTexture? {
        let width = image.width, height = image.height, stride = width * 4
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width,
                                                                  height: height, mipmapped: true)
        descriptor.usage = .shaderRead
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor),
              let color = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: stride, space: color,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let bytes = context.data else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        texture.replace(region: MTLRegionMake2D(0,0,width,height), mipmapLevel: 0, withBytes: bytes, bytesPerRow: stride)
        return texture
    }

    init?(image: CGImage, seed: UInt64, grip: PaperGrip, scale: CGFloat,
          canvas: CGSize, sheetOrigin: CGPoint, theme: DailyTheme) {
        let strip = PaperHeader(theme: theme, seed: seed, tornCount: grip.sheetNumber)
        let bounds = PaperHeader.rect
        guard let metal = PaperPipelines.shared,
              let fixed = Snapshot.cgImage(of: strip, scale: CGFloat(image.width) / Metrics.pageW),
              let header = Self.printTexture(fixed, device: metal.device),
              let ink = Self.printTexture(image, device: metal.device),
              let command = metal.queue.makeCommandBuffer(),
              let blit = command.makeBlitCommandEncoder() else { return nil }
        blit.generateMipmaps(for: header)
        blit.generateMipmaps(for: ink)
        blit.endEncoding()
        command.commit()
        self.metal = metal
        self.ink = ink
        self.header = header
        self.grip = grip
        sheet = PaperDynamics(pull: grip.pull)
        let length = sheet.positions.count * MemoryLayout<SIMD3<Float>>.stride
        buffers = (0..<3).compactMap { _ in metal.device.makeBuffer(length: length, options: .storageModeShared) }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: 768,
                                                                  height: 768, mipmapped: false)
        descriptor.storageMode = .private
        descriptor.usage = [.shaderRead, .renderTarget]
        let contour = tearEdgePoints(seed: seed, width: Metrics.pageW)
        let heights: [Float] = (0..<metal.width).map { column in
            let x = CGFloat(column) * Metrics.pageW / CGFloat(metal.width - 1)
            let j = max(1, contour.firstIndex(where: { $0.x >= x }) ?? contour.count-1)
            let a = contour[j-1], b = contour[j]
            return Float(a.y + (b.y-a.y) * (x-a.x) / (b.x-a.x))
        }
        guard buffers.count == 3, let depths = metal.device.makeTexture(descriptor: descriptor),
              let edge = metal.device.makeBuffer(bytes: heights, length: heights.count * MemoryLayout<Float>.stride)
        else { return nil }
        self.edge = edge
        self.depths = depths
        view = TransparentPaperView(frame: CGRect(origin: .zero, size: canvas), device: metal.device)
        let stock: SIMD3<Float>
        switch theme {
        case .kinun: stock = Kinun.paperRGB
        case .koyomi: stock = SIMD3(0.949, 0.914, 0.827)
        default: stock = SIMD3(0.978, 0.969, 0.936)
        }
        frame = PaperFrame(viewport: .init(Float(canvas.width),Float(canvas.height),Float(sheetOrigin.x),Float(sheetOrigin.y)),
                           page: .init(Float(Metrics.pageW),Float(Metrics.pageH),Float(scale),Float(Metrics.tearY)),
                           grid: .init(UInt32(PaperDynamics.columns),UInt32(PaperDynamics.rows),
                                       UInt32(metal.subdivisions.x),UInt32(metal.subdivisions.y)),
                           light: .init(0,0,640,PaperDynamics.eye), stock: .init(stock,1),
                           header: .init(Float(bounds.minX), Float(bounds.minY), Float(bounds.width), Float(bounds.height)))
        super.init()
        view.isPaused = true
        view.enableSetNeedsDisplay = false
        view.colorPixelFormat = .bgra8Unorm
        view.depthStencilPixelFormat = .depth32Float
        view.clearColor = MTLClearColorMake(0, 0, 0, 0)
        #if os(iOS)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.layer.isOpaque = false
        view.isUserInteractionEnabled = false
        #else
        view.layer?.isOpaque = false
        #endif
        view.delegate = self
    }

    func start(dismissSurface: @escaping () -> Void) {
        self.dismissSurface = dismissSurface
        lastTime = CACurrentMediaTime()
        #if os(macOS)
        // A transparent child window can receive zero view display-link
        // callbacks on Mac. Tie the clock to its screen and keep a watchdog
        // in the tracking run loop for screen changes and occlusion.
        let timer = Timer(timeInterval: 1.0/60, target: self, selector: #selector(checkClock), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        fallback = timer
        guard let screen = view.window?.screen else { tick(); return }
        let link = screen.displayLink(target: self, selector: #selector(refresh))
        #else
        let link = CADisplayLink(target: self, selector: #selector(tick))
        #endif
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        displayLink = link
        view.draw()
    }

    func settle(completion: @escaping () -> Void) {
        sheet.settle(on: grip.pull.attachedSeam)
        endTime = CACurrentMediaTime() + 1.6
        onSettled = completion
    }

    func drop(velocity: CGSize, completion: (() -> Void)? = nil) {
        sheet.release(velocity)
        endTime = CACurrentMediaTime() + 2 + Double((frame.viewport.y-frame.viewport.w)/(frame.page.z*900))
        onSettled = completion
    }

    func close() {
        #if os(macOS)
        fallback?.invalidate()
        fallback = nil
        #endif
        displayLink?.invalidate()
        displayLink = nil
        view.delegate = nil
        dismissSurface?()
        dismissSurface = nil
        let completion = onSettled
        onSettled = nil
        completion?()
    }

    #if os(macOS)
    @objc private func refresh() {
        lastRefresh = CACurrentMediaTime()
        if lastRefresh - lastTime > 0.004 { tick() }
    }

    @objc private func checkClock() {
        // Also cover the first frame while the display link is starting.
        if CACurrentMediaTime() - lastRefresh > 0.026 { tick() }
    }
    #endif

    @objc private func tick() {
        let now = CACurrentMediaTime()
        if sheet.settled || now >= (endTime ?? .infinity) { close(); return }
        // Carry fractional steps across refreshes (60/80/90/120 Hz). Bound
        // catch-up after a stall rather than integrating one large time step.
        let dt = Double(PaperDynamics.dt)
        remainder = min(5 * dt, remainder + now - lastTime)
        lastTime = now
        while remainder >= dt && !sheet.settled {
            sheet.step(grip.pull)
            remainder -= dt
        }
        // Submit the final hanging pose before handing the leaf back to SwiftUI.
        if sheet.falling && frame.viewport.w + (sheet.minY-25)*frame.page.z > frame.viewport.y {
            close()
            return
        }
        view.draw()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let drawable = view.currentDrawable, let pass = view.currentRenderPassDescriptor,
              let command = metal.queue.makeCommandBuffer(), available.wait(timeout: .now()) == .success else { return }
        let gate = available
        command.addCompletedHandler { _ in gate.signal() }
        let buffer = buffers[slot]
        slot = (slot + 1) % buffers.count
        sheet.positions.withUnsafeBytes { buffer.contents().copyMemory(from: $0.baseAddress!, byteCount: $0.count) }

        // Center the light frustum on the paper, including during free flight.
        var low = SIMD2<Float>(repeating: .infinity), high = -low
        for p in sheet.positions {
            let q = SIMD2(p.x + 0.32*p.z, p.y + 0.44*p.z)
            low = simd_min(low, q)
            high = simd_max(high, q)
        }
        frame.light.x = floor((low.x + high.x - frame.light.z) * 0.5)
        frame.light.y = floor((low.y + high.y - frame.light.z) * 0.5)
        let seam = sheet.settling ? grip.pull.attachedSeam : grip.pull.seam
        frame.torn = SIMD2(Float(seam.left), Float(seam.right)) * (frame.page.x / Float(PaperSeam.count))
        let size = MemoryLayout<PaperFrame>.stride
        func surface(_ draw: MTLRenderCommandEncoder, shadow: Bool) {
            draw.setRenderPipelineState(shadow ? metal.shadow : metal.render)
            draw.setDepthStencilState(metal.depth)
            draw.setCullMode(.none)
            draw.setFrontFacing(.clockwise)
            draw.setVertexBuffer(buffer, offset: 0, index: 0)
            draw.setVertexBuffer(edge, offset: 0, index: 1)
            draw.setVertexBytes(&frame, length: size, index: 2)
            var flag: UInt32 = shadow ? 1 : 0
            draw.setVertexBytes(&flag, length: 4, index: 3)
            draw.drawIndexedPrimitives(type: .triangle, indexCount: metal.indexCount, indexType: .uint16,
                                       indexBuffer: metal.indices, indexBufferOffset: 0)
        }
        let light = MTLRenderPassDescriptor()
        light.depthAttachment.texture = depths
        light.depthAttachment.loadAction = .clear
        light.depthAttachment.storeAction = .store
        light.depthAttachment.clearDepth = 1
        if let draw = command.makeRenderCommandEncoder(descriptor: light) {
            surface(draw, shadow: true)
            draw.endEncoding()
        }
        if let draw = command.makeRenderCommandEncoder(descriptor: pass) {
            draw.setFragmentBytes(&frame, length: size, index: 0)
            draw.setFragmentTexture(ink, index: 0)
            draw.setFragmentTexture(depths, index: 1)
            draw.setFragmentTexture(header, index: 2)
            // The sheet writes depth first. Only its exposed surroundings need
            // the lower layer's filtered cast shadow.
            surface(draw, shadow: false)
            draw.setRenderPipelineState(metal.receiver)
            draw.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
            draw.endEncoding()
        }
        command.present(drawable)
        command.commit()
        #if os(iOS)
        lastSubmission = CACurrentMediaTime()
        #endif
    }
}
