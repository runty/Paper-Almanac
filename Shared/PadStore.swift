import Combine
import SwiftUI

@MainActor
final class PadStore: ObservableObject {
    static let shared = PadStore()
    @Published private(set) var top: Sheet
    @Published private(set) var next: Sheet
    @Published private(set) var tornCount: Int
    @Published private(set) var seam: PaperSeam
    @Published var activitySide: ActivityPreference.Side?
    @Published var calendarLayout = DailyTheme.savedCalendarLayout
    @Published var theme = DailyTheme.current
    @Published private var dates: PadDates
    private var fetching: Task<Void, Never>?
    private var midnight: Timer?
    private var paperChanges: AnyCancellable?
    private var cache: [String: PrintedDay] = [:]
    static let advanceKey = "pad.advancedCivilDay"
    static let heldDayKey = "pad.heldCivilDay"
    static let paperKey = "pad.paper"
    private let defaults: UserDefaults
    private let currentCivilDay: () -> String
    private var paperDay: String?

    private struct StoredPaper: Codable {
        let tornCount: Int
        let left: Int
        let right: Int
        let liveDay: String?

        @MainActor static func read(from defaults: UserDefaults) -> (count: Int, seam: PaperSeam, liveDay: String?)? {
            guard let data = defaults.data(forKey: PadStore.paperKey),
                  let stored = try? JSONDecoder().decode(Self.self, from: data),
                  (0..<Int.max).contains(stored.tornCount),
                  let seam = PaperSeam(left: stored.left, right: stored.right) else { return nil }
            return (stored.tornCount, seam, stored.liveDay)
        }
    }

    init(defaults: UserDefaults = .standard, currentCivilDay: @escaping () -> String = { CivilDay.label() }) {
        self.defaults = defaults
        self.currentCivilDay = currentCivilDay
        let stored = StoredPaper.read(from: defaults)
        tornCount = stored?.count ?? 0
        seam = stored?.seam ?? PaperSeam()
        let state = PadDates(today: currentCivilDay(), advance: defaults.string(forKey: Self.advanceKey),
                             heldDay: defaults.string(forKey: Self.heldDayKey))
        paperDay = stored == nil ? state.live : stored?.liveDay
        dates = state
        top = Sheet(label: state.visible, loading: true)
        next = Sheet(label: state.visible, loading: true)
        updatePaperForLiveDay()
        paperChanges = NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refreshPaper() }
        show()
        scheduleMidnight()
    }
    var automaticallyUpdatesDate: Bool { dates.automaticallyUpdatesDate }
    var canTear: Bool { CivilDay.step(top.label, 1) == next.label && next.page != nil && top.page != nil }
    var remainingFraction: Double {
        CivilDay.remainingPaper(on: top.label)
    }
    func updateSkySite(_ site: SkySite?) {
        if top.skySite != site { top.skySite = site }
        if next.skySite != site { next.skySite = site }
    }

    func refreshToday() {
        let previous = dates.visible
        readDates()
        if dates.visible != previous || (!top.loading && top.page == nil) { show() }
        saveDates()
        scheduleMidnight()
    }

    func recordTear(_ progress: PaperSeam, onSheet expectedSheet: Int? = nil) {
        let expectedSheet = expectedSheet ?? tornCount
        refreshPaperForInteraction()
        guard expectedSheet == tornCount, !progress.detached else { return }
        // A second window can have opened the other end of this same seam.
        // Keep both cuts, leaving the final bridge for the explicit tear action.
        let left = min(max(seam.left, progress.left), PaperSeam.count - 1 - seam.right)
        let right = min(max(seam.right, progress.right), PaperSeam.count - 1 - left)
        guard let merged = PaperSeam(left: left, right: right), merged != seam else { return }
        savePaper(tornCount: tornCount, seam: merged)
    }

    func tear() {
        refreshPaperForInteraction()
        advancePaper(onSheet: tornCount)
    }

    func tear(onSheet expectedSheet: Int) {
        refreshPaperForInteraction()
        advancePaper(onSheet: expectedSheet)
    }

    private func advancePaper(onSheet expectedSheet: Int) {
        guard canTear, expectedSheet == tornCount, tornCount < Int.max - 1 else { return }
        dates.tear()
        saveDates()
        savePaper(tornCount: tornCount + 1, seam: PaperSeam())
        show()
    }
    func browse(_ label: String) { dates.browse(label); show() }
    func openDay(_ url: URL) -> Bool {
        guard url.scheme == "tungshingdaily", url.host == "day",
              CivilDay.step(url.lastPathComponent, 0) != nil else { return false }
        browse(url.lastPathComponent)
        activitySide = nil
        return true
    }
    func step(_ delta: Int) { if let day = CivilDay.step(dates.visible, delta) { browse(day) } }
    func today() {
        readDates()
        dates.returnToToday()
        saveDates()
        stampPaperDay()
        show()
    }

    func setAutomaticallyUpdatesDate(_ enabled: Bool) {
        let previous = dates.visible
        readDates()
        dates.setAutomaticallyUpdatesDate(enabled)
        saveDates()
        stampPaperDay()
        scheduleMidnight()
        if dates.visible != previous { show() }
    }

    private func refreshPaperForInteraction() {
        refreshPaper()
        if paperDay != dates.live || (automaticallyUpdatesDate && currentCivilDay() != dates.today) {
            refreshToday()
        }
    }

    private func refreshPaper() {
        guard let stored = StoredPaper.read(from: defaults), stored.count >= tornCount,
              stored.count > tornCount || (stored.seam.left >= seam.left && stored.seam.right >= seam.right) else { return }
        paperDay = stored.liveDay
        applyPaper(tornCount: stored.count, seam: stored.seam)
    }

    private func updatePaperForLiveDay() {
        // An unstamped persisted tear has no known day. Keep it and stamp it on first read.
        guard automaticallyUpdatesDate, let paperDay, paperDay != dates.live,
              seam.broken > 0, tornCount < Int.max - 1 else {
            stampPaperDay()
            return
        }
        // Replacing the damaged sheet also invalidates any grip still holding it.
        savePaper(tornCount: tornCount + 1, seam: PaperSeam())
    }

    private func stampPaperDay() {
        if paperDay != dates.live { savePaper(tornCount: tornCount, seam: seam) }
    }

    private func savePaper(tornCount: Int, seam: PaperSeam) {
        paperDay = dates.live
        let stored = StoredPaper(tornCount: tornCount, left: seam.left, right: seam.right, liveDay: paperDay)
        if let encoded = try? JSONEncoder().encode(stored) {
            defaults.set(encoded, forKey: Self.paperKey)
        }
        applyPaper(tornCount: tornCount, seam: seam)
    }

    private func applyPaper(tornCount: Int, seam: PaperSeam) {
        if self.tornCount != tornCount { self.tornCount = tornCount }
        if self.seam != seam { self.seam = seam }
    }

    private func readDates() {
        refreshPaper()
        dates.refresh(currentCivilDay(), persistedAdvance: defaults.string(forKey: Self.advanceKey),
                      persistedHeldDay: defaults.string(forKey: Self.heldDayKey))
        updatePaperForLiveDay()
    }

    private func saveDates() {
        if defaults.string(forKey: Self.advanceKey) != dates.advance {
            defaults.set(dates.advance, forKey: Self.advanceKey)
        }
        if defaults.string(forKey: Self.heldDayKey) != dates.heldDay {
            defaults.set(dates.heldDay, forKey: Self.heldDayKey)
        }
    }

    private func scheduleMidnight() {
        midnight?.invalidate()
        midnight = nil
        guard automaticallyUpdatesDate else { return }
        let timer = Timer(fire: CivilDay.nextMidnight(after: .now), interval: 0, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.refreshToday() }
        }
        RunLoop.main.add(timer, forMode: .common)
        midnight = timer
    }
    private func show() {
        fetching?.cancel()
        let label = dates.visible
        if top.label != label { activitySide = nil }
        let tomorrow = CivilDay.step(label, 1)
        func sheet(_ key: String) -> Sheet { Sheet(label: key, page: cache[key], loading: cache[key] == nil && CivilDay.range.contains(key)) }
        top = sheet(label)
        next = sheet(tomorrow ?? label)
        fetching = Task {
            for key in [label, tomorrow].compactMap({ $0 }) where CivilDay.range.contains(key) {
                guard !Task.isCancelled else { return }
                let result: PrintedDay?
                if let cached = cache[key] { result = cached } else { result = try? await DayReader.load([key]).first }
                guard !Task.isCancelled else { return }
                if let result {
                    if cache.count > 31 { cache.removeAll(keepingCapacity: true) }
                    cache[key] = result
                }
                let sheet = Sheet(label: key, page: result)
                if top.label == key { top = sheet }
                if next.label == key { next = sheet }
            }
        }
    }
}
