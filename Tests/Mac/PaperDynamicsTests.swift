import Combine
import XCTest
import simd

final class PaperDynamicsTests: XCTestCase {
    func testLiftAndSidewaysBrushDoNotLoadPerforation() {
        var pull = PaperPull(at: CGPoint(x: 20, y: 372), seed: tearSeed(for: 0))
        for delta in [CGSize(width: 0, height: -350), CGSize(width: 115, height: 4), .zero] {
            pull.move(delta)
            XCTAssertEqual(pull.seam.broken, 0)
            XCTAssertEqual(PaperHang(pull.attachedSeam).angle, 0)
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

    func testHangingLeafCanContinueFromTheOtherSide() {
        let tug = CGSize(width: 0, height: 62)
        var first = PaperPull(at: CGPoint(x: 15, y: 375), seed: 103)
        first.move(tug)
        let leftTear = first.attachedSeam
        XCTAssertLessThan(PaperHang(leftTear).angle, 0)
        first.move(.zero)
        XCTAssertEqual(first.attachedSeam, leftTear)

        var second = PaperPull(at: CGPoint(x: 285, y: 375), seed: 103, seam: leftTear)
        XCTAssertEqual(second.attachedSeam, leftTear)
        second.move(tug)
        let twoSidedTear = second.attachedSeam
        XCTAssertEqual(twoSidedTear.left, leftTear.left)
        let pose = PaperHang(twoSidedTear)
        XCTAssertGreaterThan(pose.position(CGPoint(x: 0, y: Metrics.tearY)).y, Metrics.tearY)
        XCTAssertGreaterThan(pose.position(CGPoint(x: Metrics.pageW, y: Metrics.tearY)).y, Metrics.tearY)
        XCTAssertEqual(pose.position(CGPoint(x: 150, y: Metrics.tearY)).y, Metrics.tearY, accuracy: 0.01)

        second.move(CGSize(width: 0, height: 200))
        XCTAssertTrue(second.seam.detached)
        // A cancelled gesture can leave the last bridge attached without undoing the earlier tear.
        XCTAssertEqual(second.attachedSeam.broken, PaperSeam.count - 1)
        XCTAssertFalse(second.attachedSeam.detached)
    }

    func testLooseCornerDropsAndTheSurvivingBindingStaysLevel() throws {
        for right in [true, false] {
            let seam = try XCTUnwrap(PaperSeam(left: right ? 0 : 55, right: right ? 55 : 0))
            let pose = PaperHang(seam)
            let attached = CGPoint(x: right ? 15 : 285, y: Metrics.tearY)
            let loose = CGPoint(x: right ? 300 : 0, y: Metrics.tearY)
            XCTAssertEqual(pose.position(attached).y, Metrics.tearY, accuracy: 0.01)
            XCTAssertGreaterThan(pose.position(loose).y - Metrics.tearY, 60)
            XCTAssertGreaterThan(pose.bounds.width, Metrics.pageW + 60)
            let corner = CGPoint(x: right ? 5 : 295, y: 395)
            let overhang = pose.position(corner)
            XCTAssertTrue(pose.contains(overhang))
            XCTAssertFalse((0...Metrics.pageW).contains(overhang.x))
            let original = pose.materialPoint(overhang)
            XCTAssertEqual(original.x, corner.x, accuracy: 0.01)
            XCTAssertEqual(original.y, corner.y, accuracy: 0.01)
        }
    }

    func testReleasedMeshAndNextGripMeetAtTheHangingPose() {
        var pull = PaperPull(at: CGPoint(x: 280, y: 300), seed: tearSeed(for: 0))
        let paper = PaperDynamics(pull: pull)
        pull.move(CGSize(width: 0, height: 130))
        XCTAssertFalse(pull.seam.detached)
        for _ in 0..<15 { paper.step(pull) }
        paper.settle(on: pull.seam)
        for _ in 0..<120 where !paper.settled { paper.step(pull) }
        XCTAssertTrue(paper.settled)
        let next = PaperDynamics(pull: PaperPull(at: CGPoint(x: 20, y: 350), seed: tearSeed(for: 0), seam: pull.seam))
        XCTAssertTrue(paper.positions == next.positions, "The final rendered pose must match the next grab exactly")
        XCTAssertGreaterThan(paper.positions[PaperDynamics.columns - 1].y, 60)
    }

    func testPaperResistsLocalBendingWhileStillLifting() {
        var pull = PaperPull(at: CGPoint(x: 20, y: 365), seed: 9)
        let paper = PaperDynamics(pull: pull)
        for frame in 1...45 {
            pull.move(CGSize(width: 0, height: -130 * CGFloat(min(frame, 30)) / 30))
            paper.step(pull)
        }

        let points = paper.positions
        let columns = PaperDynamics.columns
        var curvature: Float = 0
        for i in points.indices {
            if i % columns > 0 && i % columns < columns - 1 {
                curvature += simd_length_squared(points[i - 1] + points[i + 1] - 2 * points[i])
            }
            if i >= columns && i < points.count - columns {
                curvature += simd_length_squared(points[i - columns] + points[i + columns] - 2 * points[i])
            }
        }

        XCTAssertLessThan(curvature, 2_700)
        XCTAssertGreaterThan(points.map(\.z).max() ?? 0, 110)
        XCTAssertEqual(pull.seam.broken, 0)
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

final class PaperTearPersistenceTests: XCTestCase {
    @MainActor func testPartialTearSurvivesNavigationAndReopening() throws {
        let suite = "paper-tear-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = PadStore(defaults: defaults, currentCivilDay: { "2026-10-21" })
        let split = try XCTUnwrap(PaperSeam(left: 13, right: 8))
        store.recordTear(split)

        store.browse("2026-10-22")
        store.theme = .fuji
        store.calendarLayout.toggle()
        store.setAutomaticallyUpdatesDate(false)
        store.setAutomaticallyUpdatesDate(true)
        store.refreshToday()
        store.today()
        XCTAssertEqual(store.seam, split)

        store.browse("2100-12-31")
        store.tear()
        XCTAssertEqual(store.seam, split, "An unavailable tear must leave the current sheet damaged")
        let reopened = PadStore(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)),
                                currentCivilDay: { "2026-10-21" })
        XCTAssertEqual(reopened.seam, split)
        XCTAssertEqual(reopened.tornCount, store.tornCount)
    }

    @MainActor func testWindowsShareDamageAndASuccessfulTearClearsIt() async throws {
        let suite = "paper-tear-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = PadStore(defaults: defaults)
        let other = PadStore(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
        let left = try XCTUnwrap(PaperSeam(left: 13, right: 0))
        let right = try XCTUnwrap(PaperSeam(left: 0, right: 8))
        let combined = try XCTUnwrap(PaperSeam(left: 13, right: 8))
        let originalSheet = store.tornCount

        store.recordTear(left, onSheet: originalSheet)
        other.recordTear(right, onSheet: originalSheet)
        XCTAssertEqual(other.seam, combined, "A second window must keep both sides of the same tear")
        let synced = expectation(description: "The first window observes the combined tear")
        let observeSync = store.$seam.first { $0 == combined }.sink { _ in synced.fulfill() }
        await fulfillment(of: [synced], timeout: 5)
        withExtendedLifetime(observeSync) {}

        let ready = expectation(description: "Both dated sheets are available for a tear")
        let observeReady = store.$top.combineLatest(store.$next).first { top, next in
            top.label == "2026-10-22" && next.label == "2026-10-23" && top.page != nil && next.page != nil
        }.sink { _ in ready.fulfill() }
        store.browse("2026-10-22")
        await fulfillment(of: [ready], timeout: 10)
        withExtendedLifetime(observeReady) {}
        XCTAssertTrue(store.canTear)
        store.tear(onSheet: originalSheet)
        XCTAssertEqual(store.top.label, "2026-10-23")
        XCTAssertEqual(store.seam, PaperSeam())
        XCTAssertEqual(store.tornCount, originalSheet + 1)

        other.recordTear(combined, onSheet: originalSheet)
        XCTAssertEqual(other.seam, PaperSeam(), "An old grip cannot reopen a new sheet")
        store.recordTear(right, onSheet: store.tornCount)
        let reopened = PadStore(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
        XCTAssertEqual(reopened.seam, right)
        XCTAssertEqual(tearSeed(for: reopened.tornCount), tearSeed(for: store.tornCount))
        XCTAssertNotEqual(reopened.tornCount, originalSheet)
    }

    @MainActor func testAutomaticRolloverClearsDamageAndInvalidatesGripsAcrossWindows() throws {
        let suite = "paper-tear-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var day = "2026-10-21"
        let store = PadStore(defaults: defaults, currentCivilDay: { day })
        let other = PadStore(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)), currentCivilDay: { day })
        let split = try XCTUnwrap(PaperSeam(left: 12, right: 6))
        let originalSheet = store.tornCount
        store.recordTear(split, onSheet: originalSheet)

        day = "2026-10-22"
        store.refreshToday()
        XCTAssertEqual(store.top.label, day)
        XCTAssertEqual(store.seam, PaperSeam())
        XCTAssertEqual(store.tornCount, originalSheet + 1)

        other.recordTear(split, onSheet: originalSheet)
        XCTAssertEqual(other.top.label, day)
        XCTAssertEqual(other.seam, PaperSeam())
        XCTAssertEqual(other.tornCount, store.tornCount)

        let newSplit = try XCTUnwrap(PaperSeam(left: 0, right: 4))
        store.recordTear(newSplit, onSheet: store.tornCount)
        other.refreshToday()
        XCTAssertEqual(other.seam, newSplit)
    }

    @MainActor func testAutomaticRolloverClearsPersistedDamageOnNextDayLaunch() throws {
        let suite = "paper-tear-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let split = try XCTUnwrap(PaperSeam(left: 12, right: 6))
        let priorSheet: Int
        do {
            let store = PadStore(defaults: defaults, currentCivilDay: { "2026-12-31" })
            store.recordTear(split)
            priorSheet = store.tornCount
        }

        let reopened = PadStore(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)),
                                currentCivilDay: { "2027-01-01" })
        XCTAssertEqual(reopened.top.label, "2027-01-01")
        XCTAssertEqual(reopened.seam, PaperSeam())
        XCTAssertEqual(reopened.tornCount, priorSheet + 1)
        reopened.recordTear(split, onSheet: priorSheet)
        XCTAssertEqual(reopened.seam, PaperSeam())
    }

    @MainActor func testHeldDayRetainsDamageAcrossMidnightAndRelaunch() throws {
        let suite = "paper-tear-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var day = "2026-10-21"
        let store = PadStore(defaults: defaults, currentCivilDay: { day })
        let split = try XCTUnwrap(PaperSeam(left: 13, right: 8))
        store.setAutomaticallyUpdatesDate(false)
        store.recordTear(split)

        day = "2026-10-22"
        store.refreshToday()
        XCTAssertEqual(store.top.label, "2026-10-21")
        XCTAssertEqual(store.seam, split)

        let reopened = PadStore(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)), currentCivilDay: { day })
        XCTAssertEqual(reopened.top.label, "2026-10-21")
        XCTAssertEqual(reopened.seam, split)
        XCTAssertEqual(reopened.tornCount, store.tornCount)
    }

    @MainActor func testClockCatchingUpToTheAdvancedDayKeepsDamage() throws {
        let suite = "paper-tear-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("2026-10-22", forKey: PadStore.advanceKey)
        let store = PadStore(defaults: defaults, currentCivilDay: { "2026-10-21" })
        let split = try XCTUnwrap(PaperSeam(left: 11, right: 4))
        store.recordTear(split)

        var day = "2026-10-22"
        let reopened = PadStore(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)), currentCivilDay: { day })
        XCTAssertEqual(reopened.top.label, day)
        XCTAssertEqual(reopened.seam, split)
        XCTAssertEqual(reopened.tornCount, store.tornCount)

        day = "2026-10-23"
        reopened.refreshToday()
        XCTAssertEqual(reopened.top.label, day)
        XCTAssertEqual(reopened.seam, PaperSeam())
    }

    @MainActor func testUnstampedPaperKeepsDamageUntilNextRollover() throws {
        let suite = "paper-tear-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data(#"{"tornCount":4,"left":12,"right":6}"#.utf8), forKey: PadStore.paperKey)
        let store = PadStore(defaults: defaults, currentCivilDay: { "2026-10-21" })
        XCTAssertEqual(store.tornCount, 4)
        XCTAssertEqual(store.seam, PaperSeam(left: 12, right: 6))

        let reopened = PadStore(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)),
                                currentCivilDay: { "2026-10-22" })
        XCTAssertEqual(reopened.tornCount, 5)
        XCTAssertEqual(reopened.seam, PaperSeam())
    }

    @MainActor func testInvalidTearDataDoesNotClearExistingDamage() throws {
        let suite = "paper-tear-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let invalid = Data(#"{"tornCount":-4,"left":50,"right":20}"#.utf8)
        defaults.set(invalid, forKey: PadStore.paperKey)
        let store = PadStore(defaults: defaults)
        XCTAssertEqual(store.tornCount, 0)
        XCTAssertEqual(store.seam, PaperSeam())

        let split = try XCTUnwrap(PaperSeam(left: 12, right: 6))
        store.recordTear(split)
        defaults.set(Data(#"{"tornCount":2,"left":35,"right":25}"#.utf8), forKey: PadStore.paperKey)
        store.refreshToday()
        XCTAssertEqual(store.seam, split)
        XCTAssertEqual(store.tornCount, 0)
    }
}
