import SwiftUI

/// Both edges are cut from the same sheet. The grain runs across the pad,
/// with occasional tufts where a group of fibres pulled out together.
nonisolated func tearEdgePoints(seed: UInt64, width: CGFloat) -> [CGPoint] {
    var rng = SeededRandom(seed: seed)
    let samples = max(1, Int(ceil(width * 3)))
    var grain: CGFloat = 0
    var depth: CGFloat = 1.5
    var target = depth
    var tuft: CGFloat = 0
    var points: [CGPoint] = []
    points.reserveCapacity(samples + 1)
    for i in 0...samples {
        if rng.unit() < 0.023 { target = rng.cg(0.55...3.9) }
        if rng.unit() < 0.03 { tuft = rng.cg(-0.48...0.91) }
        depth += 0.067 * (target - depth)
        tuft *= 0.82
        grain = grain * 0.79 + rng.cg(-0.22...0.22)
        let fibre = rng.cg(-0.14...0.14)
        let y = max(0.2, depth + tuft + grain + fibre)
        points.append(CGPoint(x: CGFloat(i) * width / CGFloat(samples), y: Metrics.tearY + y))
    }
    return points
}

nonisolated struct StubShape: Shape {
    let seed: UInt64
    var loose = false

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let edge = tearEdgePoints(seed: seed, width: rect.width)
        let y = loose ? rect.maxY : rect.minY
        path.move(to: CGPoint(x: rect.minX, y: y))
        for point in edge { path.addLine(to: CGPoint(x: point.x + rect.minX, y: point.y + rect.minY)) }
        path.addLine(to: CGPoint(x: rect.maxX, y: y))
        path.closeSubpath()
        return path
    }
}

/// Fracture through the paper thickness exposes unprinted pulp. Paint small
/// overlapping splinters and tapered filaments in material coordinates, so
/// the same strands follow the loose page throughout the drag.
struct PaperFibres: View {
    let seed: UInt64
    let loose: Bool

    var body: some View {
        Canvas { context, size in
            let edge = tearEdgePoints(seed: seed, width: size.width)
            let direction: CGFloat = loose ? -1 : 1
            var rng = SeededRandom(seed: seed ^ (loose ? 0xFF21 : 0x2AC4))
            let white = Color(red: 1, green: 0.997, blue: 0.969)
            let pulp = Color(red: 0.79, green: 0.74, blue: 0.66)
            let shade = Color(red: 0.28, green: 0.22, blue: 0.16)
            var fringe = Path()
            fringe.addLines(edge)
            context.stroke(fringe, with: .color(pulp.opacity(0.36)), lineWidth: 0.44)
            var wisp = SeededRandom(seed: seed ^ (loose ? 0x90F8 : 0x63EE))
            var lean: CGFloat = 0
            for p in edge {
                lean = 0.9 * lean + rng.cg(-0.24...0.24)
                let tuft = rng.unit() < 0.065
                let length = tuft ? rng.cg(0.45...1.32) : rng.cg(0.06...0.46)
                let across = rng.cg(-0.46...0.46) + lean
                let end = CGPoint(x: p.x + across * length, y: p.y + direction * length)
                let root = CGPoint(x: p.x - across * 0.32, y: p.y - direction * rng.cg(0.06...0.7))
                let halfWidth = rng.cg(0.05...0.22)
                var filament = Path()
                filament.move(to: CGPoint(x: root.x - halfWidth, y: root.y))
                filament.addQuadCurve(to: end, control: CGPoint(x: p.x - halfWidth, y: p.y))
                filament.addQuadCurve(to: CGPoint(x: root.x + halfWidth, y: root.y),
                                      control: CGPoint(x: p.x + halfWidth, y: p.y))
                filament.closeSubpath()
                if tuft {
                    var shadow = context
                    shadow.translateBy(x: 0.08, y: 0.18)
                    shadow.fill(filament, with: .color(shade.opacity(0.32)))
                    // Occasional longer strands catch light just above the stock.
                    let reach = wisp.cg(0.48...1.96)
                    let drift = wisp.cg(-1.25...1.25) * reach
                    let tip = CGPoint(x: p.x + drift, y: p.y + direction * reach)
                    var hair = Path()
                    hair.move(to: root)
                    hair.addCurve(to: tip, control1: p, control2: CGPoint(
                        x: end.x + drift * 0.45, y: end.y + direction * wisp.cg(-0.4...0.88)))
                    shadow.stroke(hair, with: .color(shade.opacity(0.52)), lineWidth: 0.13)
                    context.stroke(hair, with: .color(white.opacity(0.93)), lineWidth: 0.16)
                }
                let color = rng.unit() < 0.28 ? pulp : white
                context.fill(filament, with: .color(color.opacity(Double(rng.cg(0.45...1)))))
            }
        }
        .frame(height: 34)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
