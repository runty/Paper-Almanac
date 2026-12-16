import XCTest
import simd

final class PaperDynamicsTests: XCTestCase {
    func testLiftAndSidewaysBrushDoNotLoadPerforation() {
        var pull = PaperPull(at: CGPoint(x: 20, y: 372), seed: tearSeed(for: 0))
        for delta in [CGSize(width: 0, height: -350), CGSize(width: 115, height: 4), .zero] {
            pull.move(delta)
            XCTAssertEqual(pull.seam.broken, 0)
        }
    }

    func testFastAndSlowTearsFromEitherCorner() {
        for i in 0..<50 {
            for side in [-1.0, 1.0] {
                let start = CGPoint(x: 150 - 132 * side, y: 374)
                let seed = tearSeed(for: i)
                var drag = PaperPull(at: start, seed: seed)
                var flick = drag
                for distance in 1...195 {
                    drag.move(CGSize(width: side * Double(distance), height: -Double(distance) * 2/3))
                    if distance == 120 {
                        XCTAssertTrue((1..<PaperSeam.count).contains(drag.seam.broken))
                        XCTAssertEqual(side > 0 ? drag.seam.right : drag.seam.left, 0)
                    }
                }
                flick.move(CGSize(width: 195 * side, height: -130))
                XCTAssertTrue(flick.seam.detached && drag.seam.detached)
                XCTAssertEqual(flick.seam.left, drag.seam.left)
            }
        }
    }

    func testPartialTearStopsAndCanBeResumed() {
        var first = PaperPull(at: CGPoint(x: 15, y: 375), seed: 103)
        let tug = CGSize(width: 0, height: 95)
        first.move(tug)
        let count = first.seam.broken
        XCTAssertTrue((1..<PaperSeam.count).contains(count))
        for _ in 0..<240 { first.move(tug) }
        first.move(.zero)
        XCTAssertEqual(first.seam.broken, count)
        var second = PaperPull(at: CGPoint(x: 295, y: 360), seed: 103, seam: first.seam)
        second.move(CGSize(width: 0, height: 95))
        XCTAssertTrue(second.seam.detached)
        second.move(.zero)
        XCTAssertTrue(second.seam.detached)
    }

    func testCurlKeepsPinsStillAndUnrollsAfterRelease() {
        var pull = PaperPull(at: CGPoint(x: 20, y: 365), seed: 9)
        let paper = PaperDynamics(pull: pull)
        let rest = paper.positions
        for i in 1...60 {
            pull.move(CGSize(width: 0, height: -5 * CGFloat(i)))
            paper.step(pull)
        }
        XCTAssertEqual(paper.positions.prefix(PaperDynamics.columns), rest.prefix(PaperDynamics.columns))
        XCTAssertGreaterThan(paper.positions.map(\.z).max()!, 60)
        XCTAssertTrue(paper.positions.allSatisfy { $0.z >= 0 })
        var strain: Float = 0
        var count = 0
        for i in rest.indices {
            for j in [i + 1, i + PaperDynamics.columns] where j < rest.count {
                if j == i+1 && j % PaperDynamics.columns == 0 { continue }
                strain += abs(simd_distance(paper.positions[i], paper.positions[j]) / simd_distance(rest[i], rest[j]) - 1)
                count += 1
            }
        }
        XCTAssertLessThan(strain / Float(count), 0.03)
        paper.settle()
        for _ in 0..<150 { paper.step(pull) }
        XCTAssertTrue(paper.settled)
    }

    func testReleaseBeforeFirstFrameStillFallsClear() {
        var pull = PaperPull(at: CGPoint(x: 280, y: 365), seed: 5)
        let paper = PaperDynamics(pull: pull)
        pull.move(CGSize(width: -225, height: -142))
        paper.release(CGSize(width: -2800, height: -860))
        for _ in 0..<210 { paper.step(pull) }
        XCTAssertTrue(paper.falling)
        XCTAssertGreaterThan(paper.minY, Float(Metrics.pageH))
        XCTAssertTrue(paper.positions.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite && $0.z >= 0 })
    }
}
