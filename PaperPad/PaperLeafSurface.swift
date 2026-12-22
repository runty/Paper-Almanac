import SwiftUI

/// The same ripped stock is used as the live Metal texture and the resting leaf.
struct LoosePaper<Face: View>: View {
    let seed: UInt64
    @ViewBuilder let face: () -> Face

    var body: some View {
        face()
            .mask(StubShape(seed: seed, loose: true))
            .overlay(alignment: .top) { PaperFibres(seed: seed, loose: true) }
    }
}

/// Offset, blur radius and opacity in page points. Metal uses the same two
/// layers to shade the page below a moving sheet.
enum PaperLighting {
    static let contact = SIMD4<Float>(0.3, 1.1, 1.1, 0.18)
    static let ambient = SIMD4<Float>(1.4, 3.2, 4.5, 0.19)
    static let mobilePad = SIMD4<Float>(0, 3, 5, 0.17)

    // SwiftUI also shadows the complete mobile pad, including the loose page.
    // Combine the two similarly sized blurs into one filter for live rendering.
    static var movingAmbient: SIMD4<Float> {
        #if os(iOS)
        var blur = (ambient + mobilePad) * 0.5
        blur.w = 1 - (1 - ambient.w) * (1 - mobilePad.w)
        return blur
        #else
        return ambient
        #endif
    }
}

extension View {
    func paperShadow(_ layer: SIMD4<Float>) -> some View {
        shadow(color: .black.opacity(Double(layer.w)), radius: CGFloat(layer.z),
               x: CGFloat(layer.x), y: CGFloat(layer.y))
    }
}

private struct BoundEdge: View {
    let seed: UInt64
    let stock: Color

    var body: some View {
        StubShape(seed: seed)
            .fill(stock)
            .frame(width: Metrics.pageW, height: 36)
            .overlay(alignment: .top) { PaperFibres(seed: seed, loose: false) }
            .compositingGroup()
            .shadow(color: .black.opacity(0.23), radius: 1.1, y: 1.2)
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// The live sheet is in a transparent window above the pad. Capture only the
/// fixed strip once per grab, so its actual fibres, hardware and soft shadows
/// can still fall across that sheet in the same place as at rest.
struct PaperHeader: View {
    let theme: DailyTheme
    let seed: UInt64
    let tornCount: Int
    static let rect = CGRect(x: -20, y: -Metrics.pageTopInset, width: Metrics.pageW + 40,
                             height: Metrics.bindingH + 26)

    var body: some View {
        ZStack(alignment: .top) {
            BoundEdge(seed: seed, stock: theme.widgetPaper)
                .offset(y: Metrics.pageTopInset)
            if tornCount > 0 {
                PadStubs(tornCount: tornCount, theme: theme.original ?? .tongsheng,
                         stock: theme == .kinun ? Kinun.paper : nil)
                    .offset(y: Metrics.pageTopInset)
            }
            ThemeBinding(theme: theme)
        }
        .frame(width: Self.rect.width, height: Self.rect.height, alignment: .top)
        #if os(iOS)
        .paperShadow(PaperLighting.mobilePad)
        #endif
        .clipped()
    }
}

struct PaperLeafSurface<Face: View>: View {
    let seed: UInt64
    let seam: PaperSeam
    let stock: Color
    let simulating: Bool
    @ViewBuilder let face: () -> Face

    var body: some View {
        if !simulating && seam.broken == 0 {
            face()
        } else {
            let pose = PaperHang(seam)
            ZStack(alignment: .top) {
                if !simulating {
                    // Light the curl in paper coordinates, before bending and rotation.
                    LoosePaper(seed: seed) {
                        face().overlay {
                            Rectangle().fill(ShaderLibrary.paperCurlLight(
                                .float2(pose.leftTip, Metrics.pageW - pose.rightTip),
                                .float2(Metrics.pageW, Metrics.tearY)
                            ))
                            .allowsHitTesting(false)
                        }
                    }
                    .distortionEffect(ShaderLibrary.paperDrape(
                        .floatArray((0...Int(Metrics.pageW)).map { Float(pose.bend(at: CGFloat($0))) }),
                        .float(Metrics.tearY), .float(PaperHang.bendDepth)
                    ), maxSampleOffset: CGSize(width: 0, height: 25))
                    .rotationEffect(.radians(pose.angle),
                                    anchor: UnitPoint(x: pose.pivot / Metrics.pageW, y: Metrics.tearY / Metrics.pageH))
                    .compositingGroup()
                    .paperShadow(PaperLighting.contact)
                    .paperShadow(PaperLighting.ambient)
                }
                BoundEdge(seed: seed, stock: stock)
            }
            .frame(width: Metrics.pageW, height: Metrics.pageH, alignment: .top)
        }
    }
}

/// Accept grabs on the overhanging corners outside the original pad.
nonisolated struct PaperHitShape: Shape {
    let seam: PaperSeam
    var origin: CGPoint = .zero

    func path(in rect: CGRect) -> Path {
        let hang = PaperHang(seam)
        var path = Path()
        let corners = [CGPoint(x: 0, y: Metrics.tearY), CGPoint(x: Metrics.pageW, y: Metrics.tearY),
                       CGPoint(x: Metrics.pageW, y: Metrics.pageH), CGPoint(x: 0, y: Metrics.pageH)]
        path.addLines(corners.map {
            let p = hang.position($0)
            return CGPoint(x: p.x + origin.x, y: p.y + origin.y)
        })
        path.closeSubpath()
        return path
    }
}
