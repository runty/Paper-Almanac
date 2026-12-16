//
//  Shapes.swift
//  himekuri
//
//  Jagged tear geometry. A torn piece and its stub share a seed so the
//  fibrous edges are complements of each other.
//

import SwiftUI

/// Both pieces use the same two scales of detail: clusters of fibers left
/// under the staples and a fine, irregular fringe along each cluster.
/// Start at the lip of the binding so the overlay never paints over the metal.
nonisolated func tearEdgePoints(seed: UInt64, width: CGFloat) -> [CGPoint] {
    var rng = SeededRandom(seed: seed)
    let clean = rng.unit() < 0.35
    var patch = false
    var depth: CGFloat = 0
    let count = max(1, Int(ceil(width / 1.5)))
    return (0...count).map { i in
        if rng.unit() < 0.052 { patch.toggle() }
        let target: CGFloat = clean ? 0.27 : (patch ? 4.6 : 0.74)
        depth += (target - depth) * 0.23
        let fiber = clean ? rng.cg(-0.3...0.3) : rng.cg(-0.86...0.86)
        return CGPoint(x: CGFloat(i) * width / CGFloat(count), y: Metrics.tearY + max(0, depth + fiber))
    }
}

/// The remnant left under the staples: jagged bottom edge, same seed.
nonisolated struct StubShape: Shape {
    let seed: UInt64

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let edge = tearEdgePoints(seed: seed, width: rect.width)
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: edge[0])
        for pt in edge.dropFirst() { p.addLine(to: pt) }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.closeSubpath()
        return p
    }
}

/// Just the torn edge polyline — stroked to catch the light on loose fibers.
nonisolated struct TearEdgeLine: Shape {
    let seed: UInt64

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let edge = tearEdgePoints(seed: seed, width: rect.width)
        p.move(to: edge[0])
        for pt in edge.dropFirst() { p.addLine(to: pt) }
        return p
    }
}
