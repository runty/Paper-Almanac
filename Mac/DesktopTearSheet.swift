import SwiftUI

struct DesktopTearSheet: View {
    struct Identity: Hashable {
        let day: String
        let theme: DailyTheme
        let calendarLayout: Bool
        let scale: CGFloat
    }

    @ObservedObject var store: PadStore
    let scale: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @State private var scene: MetalPaperScene?
    @State private var grip: PaperGrip?
    @State private var seam = PaperSeam()
    @GestureState private var gestureActive = false

    private var face: SheetView {
        SheetView(sheet: store.top, theme: store.theme, calendarLayout: store.calendarLayout)
    }

    var body: some View {
        ZStack {
            face.opacity(scene == nil ? 1 : 0)
            if scene != nil {
                // The fixed half of the perforation stays under the binding.
                face.mask(StubShape(seed: tearSeed(for: store.tornCount)))
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
        .simultaneousGesture(drag)
        .onContinuousHover { phase in
            if case .active(let point) = phase, canGrab(point) {
                (grip != nil ? NSCursor.closedHand : .openHand).set()
            } else { NSCursor.arrow.set() }
        }
        .onAppear { if !reducedMotion { MetalPaperScene.prepare() } }
        .onChange(of: gestureActive) { if !gestureActive && grip != nil { settle() } }
        .onChange(of: reducedMotion) { cancel() }
        .onDisappear { cancel() }
    }

    private func canGrab(_ point: CGPoint) -> Bool { point.y >= Metrics.pageH * (1 - Metrics.tearZone) }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 4)
            .updating($gestureActive) { _, active, _ in active = true }
            .onChanged { value in
                guard store.canTear, canGrab(value.startLocation) else { return }
                if grip == nil {
                    cancel()
                    let seed = tearSeed(for: store.tornCount)
                    let handle = PaperGrip(at: value.startLocation, seed: seed, seam: seam)
                    grip = handle
                    if !reducedMotion, let image = Snapshot.cgImage(of: face, scale: 2 * scale) {
                        scene = MetalPaperScene(image: image, seed: seed, grip: handle, scale: scale, theme: store.theme)
                    }
                    NSCursor.closedHand.set()
                }
                grip?.move(value.translation)
            }
            .onEnded { value in
                guard let grip else { return }
                NSCursor.openHand.set()
                grip.move(value.translation)
                guard store.canTear, grip.pull.seam.detached else { settle(); return }
                self.grip = nil
                scene?.drop(velocity: value.velocity)
                scene = nil // The display link owns the falling sheet.
                store.tear()
            }
    }

    private func settle() {
        if let partial = grip?.pull.seam, !partial.detached { seam = partial }
        grip = nil
        NSCursor.openHand.set()
        scene?.settle { scene = nil }
    }

    private func cancel() {
        if grip != nil { NSCursor.arrow.set() }
        grip = nil
        scene?.close()
        scene = nil
    }
}

@MainActor private extension MetalPaperScene {
    convenience init?(image: CGImage, seed: UInt64, grip: PaperGrip, scale: CGFloat, theme: DailyTheme) {
        guard let pad = NSApp.windows.first(where: { $0 is PaperWindow }), let screen = pad.screen else { return nil }
        let canvas = NSRect(x: pad.frame.midX - 570*scale, y: screen.frame.minY,
                            width: 1140*scale, height: screen.frame.height).intersection(screen.frame)
        let origin = CGPoint(x: pad.frame.midX - Metrics.pageW*scale/2 - canvas.minX,
                             y: canvas.maxY - pad.frame.maxY + (theme.blockTopPad + Metrics.pageTopInset)*scale)
        self.init(image: image, seed: seed, grip: grip, scale: scale,
                  canvas: canvas.size, sheetOrigin: origin, theme: theme)
        let window = NSWindow(contentRect: canvas, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.isReleasedWhenClosed = false
        window.level = pad.level
        window.collectionBehavior = pad.collectionBehavior
        window.contentView = view
        pad.addChildWindow(window, ordered: .above)
        window.orderFront(nil)
        start {
            window.parent?.removeChildWindow(window)
            window.orderOut(nil)
            window.contentView = nil
            window.close()
        }
    }
}
