import Foundation
import simd

/// A brittle perforation under displacement control. Only the two exposed tips
/// can fail. Work spent separating a bridge can't be spent again by holding
/// still or reversing the same stroke. The seam survives putting the sheet down.
struct PaperSeam {
    static let count = 60
    private(set) var left = 0
    private(set) var right = 0
    var broken: Int { left + right }
    var detached: Bool { broken == Self.count }

    fileprivate mutating func breakBridge(fromLeft: Bool) {
        if fromLeft { left += 1 } else { right += 1 }
    }
}

/// The pointer supplies two coordinates of a pinch. Resolve them into bending
/// slack, shear and tensile opening, in unscaled page points. Fracture runs on
/// input samples, independent of render cadence (including the mouse-up sample).
struct PaperPull {
    let grab: SIMD2<Float>
    private(set) var seam: PaperSeam
    private(set) var delta = SIMD2<Float>.zero
    private let strength: [Float]
    private var spent: Float = 0

    init(at point: CGPoint, seed: UInt64, seam: PaperSeam = PaperSeam()) {
        grab = SIMD2(Float(point.x), max(Float(point.y), Float(Metrics.tearY) + 6))
        self.seam = seam
        var rng = SeededRandom(seed: seed)
        strength = (0..<PaperSeam.count).map { _ in rng.range(0.68...1.32) }
    }

    mutating func move(_ translation: CGSize) {
        delta = SIMD2(Float(translation.width), Float(translation.height))
        guard !seam.detached else { return }
        let span = grab.y - Float(Metrics.tearY)
        let across = abs(delta.x)
        let opening = max(0, abs(span + delta.y) - span)
        // A sideways brush folds the edge. Diagonal peeling loads it in shear.
        let obliquity = min(1, max(0, (abs(delta.y) - 0.12 * across) / max(1, 0.30 * across)))
        let shear = max(0, across - min(34, span * 0.09)) * obliquity
        let travel = hypotf(opening, shear)
        // A compliant grip first loads the intact header, then yields as
        // bridges part. At yield, incremental work is proportional to travel.
        let available = max(0, travel - 32)
        let balance = 1 - 2 * grab.x / Float(Metrics.pageW) + 0.66 * delta.x / max(1, travel)
        while !seam.detached {
            let l = seam.left, r = PaperSeam.count - 1 - seam.right
            let bias = balance + 0.32 * Float(seam.left - seam.right) / Float(PaperSeam.count)
            let fromLeft = strength[l] - bias < strength[r] + bias
            // Less support near the last fibers gives a short accelerating unzip.
            let remaining = Float(PaperSeam.count - seam.broken) / Float(PaperSeam.count)
            let cost = (1.1 + 1.35 * remaining) * strength[fromLeft ? l : r]
            guard available >= spent + cost else { break }
            spent += cost
            seam.breakBridge(fromLeft: fromLeft)
        }
    }
}

/// Position-based thin shell. Distances resist stretch and shear, second
/// differences resist bending. The pinch acts on a small patch of stock, not
/// the entire print. Coordinates are page points, +y down, +z toward the eye.
final class PaperDynamics {
    typealias V = SIMD3<Float>
    static let columns = 21, rows = 27
    static let dt: Float = 1 / 120
    static let eye: Float = 1800
    private static let width = Float(Metrics.pageW), height = Float(Metrics.pageH)
    private static let top = Float(Metrics.tearY)
    private static let dx = width / Float(columns - 1), dy = (height - top) / Float(rows - 1)

    private struct Link {
        let a, b: Int
        let length: Float
    }
    private struct Bend {
        let mid, step: Int
    }
    private static let rest: [V] = (0..<rows * columns).map {
        V(Float($0 % columns) * dx, top + Float($0 / columns) * dy, 0)
    }
    private static let links: [Link] = {
        var list = [Link]()
        for i in rest.indices {
            let x = i % columns, y = i / columns
            func connect(_ j: Int) { list.append(Link(a: i, b: j, length: simd_distance(rest[i], rest[j]))) }
            if x > 0 { connect(i - 1) }
            if y > 0 {
                connect(i - columns)
                if x > 0 { connect(i - columns - 1) }
                if x + 1 < columns { connect(i - columns + 1) }
            }
        }
        return list
    }()
    private static let bends: [Bend] = {
        var list = [Bend]()
        for i in rest.indices {
            let x = i % columns, y = i / columns
            if x > 0 && x + 1 < columns { list.append(Bend(mid: i, step: 1)) }
            if y > 0 && y + 1 < rows { list.append(Bend(mid: i, step: columns)) }
        }
        return list
    }()

    private(set) var positions = rest
    private var previous = rest
    private var inverseMass = [Float](repeating: 1, count: rest.count)
    private let grab: SIMD2<Float>
    private var heldPatch = [(index: Int, weight: Float)]()
    private var targets = rest
    private var follow = SIMD2<Float>.zero
    private var left: Int, right: Int
    private var firstPin = 0, lastPin = columns - 1
    private var impulse: SIMD2<Float>?
    private(set) var falling = false
    private(set) var settling = false
    private(set) var settled = false
    private(set) var minY: Float = 0

    init(pull: PaperPull) {
        grab = pull.grab
        left = pull.seam.left
        right = pull.seam.right
        for (i, r) in Self.rest.enumerated() {
            let d = simd_distance(SIMD2(r.x, r.y), grab)
            if d < 67 {
                let weight = expf(-d*d / 970)
                heldPatch.append((i, weight))
            }
        }
    }

    func settle() { settling = true }
    func release(_ velocity: CGSize) {
        impulse = SIMD2(Float(velocity.width), Float(velocity.height))
    }

    private func updatePins(_ seam: PaperSeam) {
        // A quick flick can cross the whole perforation between display
        // frames. Give the separation wave finite speed even in that case.
        left += min(seam.left - left, 6)
        right += min(seam.right - right, 6)
        let segments = Self.columns - 1
        firstPin = (left * segments + PaperSeam.count - 1) / PaperSeam.count
        lastPin = segments - (right * segments + PaperSeam.count - 1) / PaperSeam.count
        if left + right == PaperSeam.count {
            firstPin = Self.columns
        } else {
            lastPin = max(firstPin, lastPin)
        }
        for i in 0..<Self.columns {
            inverseMass[i] = i >= firstPin && i <= lastPin ? 0 : 1
        }
    }

    /// Roll the local tangent under the fingertip as it moves into the page.
    /// Project the grip into the intersection of the reach spheres of the
    /// surviving pins. Excess motion loads the seam instead of stretching ink.
    private func pinch(_ delta: SIMD2<Float>) {
        let span = grab.y - Self.top
        let side: Float = grab.x < Self.width / 2 ? 1 : -1
        let upward = max(0, -delta.y)
        let inward = max(0, side * delta.x)
        let lift = hypotf(upward, inward)
        let distance = simd_length(delta)
        let axis = SIMD2(side * inward, -upward) / max(lift, 0.001)
        let angle = 2.60 * (1 - expf(-lift / 74))
        let height = min(span * 0.72, 30 * (1 - expf(-distance / 32)) + 60 * (1 - expf(-lift / 64)))
        let screen = grab + delta
        let center = SIMD2(Self.width, Self.height) * 0.5
        let xy = screen + (center - screen) * (height / Self.eye)
        var goal = V(xy.x, xy.y, height)
        if firstPin <= lastPin {
            let anchor = V(grab.x, grab.y, 0)
            for _ in 0..<2 {
                for i in firstPin...lastPin {
                    let pin = Self.rest[i]
                    let reach = simd_distance(anchor, pin)
                    let d = goal - pin
                    goal = pin + d * min(1, reach / max(0.01, simd_length(d)))
                }
            }
        }
        let turn = V(axis.x * (cosf(angle)-1), axis.y * (cosf(angle)-1), -sinf(angle))
        for (i, _) in heldPatch {
            let r = Self.rest[i]
            let offset = SIMD2(r.x, r.y) - grab
            let rotated = goal + V(offset.x, offset.y, 0) + turn * simd_dot(axis, offset)
            targets[i] = V(rotated.x, rotated.y, max(0, rotated.z))
        }
    }

    func step(_ pull: PaperPull) {
        let dt = Self.dt
        updatePins(pull.seam)
        let attached = firstPin <= lastPin
        if !attached, let impulse {
            // Conserve the sheet's motion. Add only the missing part of the
            // hand velocity, with a moment about the pinch for off-centre throws.
            let v = impulse * min(1, 1200 / max(1, simd_length(impulse)))
            var mean = V.zero
            for i in positions.indices { mean += positions[i] - previous[i] }
            mean /= Float(positions.count) * dt
            for i in positions.indices {
                let r = Self.rest[i]
                let fraction = 0.36 + 0.38 * expf(-simd_distance(SIMD2(r.x, r.y), grab) / 145)
                previous[i] += (mean - V(v.x, v.y, 0)) * dt * fraction
            }
            self.impulse = nil
            falling = true
        }
        let held = !settling && !falling
        if held {
            let error = pull.delta - follow
            follow += error * min(0.67, 13 / max(1, simd_length(error)))
            pinch(follow)
        }

        // Verlet prediction. Normal pressure is quadratic in broadside speed,
        // so a flat, falling leaf catches more air than an edge-on one.
        let damping: Float = falling ? 0.994 : (settling ? 0.85 : 0.925)
        let gravity = V(0, falling ? 2750 : (attached ? 105 : 1350), 0)
        let w = Self.columns
        for i in positions.indices {
            let p = positions[i]
            var v = (p - previous[i]) * damping
            var force = gravity
            if falling {
                let x = i % w
                let u = positions[x+1 < w ? i+1 : i] - positions[x > 0 ? i-1 : i]
                let t = positions[i+w < positions.count ? i+w : i] - positions[i >= w ? i-w : i]
                let n = simd_cross(u, t)
                let normal = n / max(0.001, simd_length(n))
                let speed = simd_dot(v, normal)
                v -= normal * speed * min(0.65, abs(speed) * 0.009)
            } else if settling {
                force = (Self.rest[i] - p) * 155
            } else if attached {
                // The hand draws the loose edge off the backing at the crack tip.
                let free = max(0, Float(max(firstPin - i % w, i % w - lastPin))) / Float(w-1)
                let peel = min(1, simd_length(follow) / 100)
                let edge = max(0, 1 - Float(i/w) / 13)
                force.z += edge * free * (13000 * peel - p.z * 205 - v.z * 1100)
            }
            if inverseMass[i] == 0 { previous[i] = Self.rest[i]; continue }
            previous[i] = p + v * min(1, 17 / max(0.001, simd_length(v))) + force * dt * dt
        }
        swap(&previous, &positions)

        for iteration in 0..<10 {
            if held {
                for (i, weight) in heldPatch {
                    let offset = targets[i] - positions[i]
                    let gain = min(0.16, 1.35 / max(1, simd_length(offset)))
                    positions[i] += offset * (gain * weight * inverseMass[i])
                }
            }
            // Project discrete curvature, sharing the correction among all
            // three particles to preserve linear and angular momentum.
            for b in Self.bends {
                let m = b.mid, a = m-b.step, c = m+b.step
                let correction = (positions[a] + positions[c] - 2 * positions[m]) * 0.061
                positions[a] -= correction * inverseMass[a]
                positions[m] += correction * (2 * inverseMass[m])
                positions[c] -= correction * inverseMass[c]
            }
            // Alternating sweep avoids a persistent bias toward either corner.
            for j in Self.links.indices {
                let l = Self.links[iteration % 2 == 0 ? j : Self.links.count-1-j]
                let a = l.a, b = l.b, wa = inverseMass[a], wb = inverseMass[b]
                let d = positions[b] - positions[a]
                let correction = d * ((1 - l.length / max(0.001, simd_length(d))) / max(1, wa+wb))
                positions[a] += correction * wa
                positions[b] -= correction * wb
            }
            for i in positions.indices { positions[i].z = max(0, positions[i].z) }
        }
        if settling {
            var error: Float = 0
            for i in positions.indices { error = max(error, simd_distance_squared(positions[i], Self.rest[i])) }
            settled = error < 0.25
        }
        if falling { minY = positions.reduce(Float.infinity) { min($0, $1.y) } }
    }
}
