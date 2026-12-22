import TungShingCore
import TungShingData

/// Converts civil dates using the daily almanac's bundled Chinese lunar calendar at fixed UTC+08:00.
public struct ChineseLunarDateConverter: Sendable {
    public struct Month: Hashable, Sendable {
        public let number: Int
        public let isLeap: Bool
        /// Lunar day numbers with Gregorian equivalents inside the supported domain.
        public let days: ClosedRange<Int>
    }

    public let gregorianDomain: CivilDateInterval
    /// Lunar years with at least one supported day, in ascending order.
    public let years: [Int]

    private let provider: Calendar2100Provider
    private let monthsByYear: [Int: [Month]]

    private static let bundled = DailyAlmanacResources.bundled.map { Self(provider: $0.provider) }

    private init(provider: Calendar2100Provider) {
        self.provider = provider
        gregorianDomain = provider.domain

        var monthsByYear: [Int: [Month]] = [:]
        for month in provider.months {
            let firstDay = max(1, Int(provider.domain.startInclusive.days(since: month.start)) + 1)
            let lastDay = min(month.days, Int(provider.domain.endExclusive.days(since: month.start)))
            guard firstDay <= lastDay else { continue }
            let choice = Month(number: month.month, isLeap: month.isLeap, days: firstDay...lastDay)
            monthsByYear[month.lunarYear, default: []].append(choice)
        }
        self.monthsByYear = monthsByYear
        years = monthsByYear.keys.sorted()
    }

    /// Loads and indexes the pinned bundle once, away from the caller's actor.
    @concurrent public static func load() async throws -> Self {
        try Task.checkCancellation()
        let bundled = Self.bundled
        try Task.checkCancellation()
        return try bundled.get()
    }

    /// Available months in calendar order, with a leap month following its regular counterpart.
    public func months(in year: Int) -> [Month] {
        monthsByYear[year] ?? []
    }

    public func lunarDate(for date: GregorianDate) -> LunarDate? {
        guard case .known(let day) = provider.lunar(year: Int(date.year), month: Int(date.month),
                                                   day: Int(date.day), profile: Calendar2100Provider.profile) else { return nil }
        return try? LunarDate(lunarYearStartingGregorianYear: day.lunarYear, month: day.month,
                              isLeapMonth: day.isLeap, day: day.day)
    }

    public func gregorianDate(for date: LunarDate) -> GregorianDate? {
        gregorianDate(year: Int(date.lunarYearStartingGregorianYear), month: Int(date.month),
                      isLeap: date.isLeapMonth, day: Int(date.day))
    }

    /// Returns nil for an invalid lunar date or a date outside the Gregorian domain.
    public func gregorianDate(year: Int, month: Int, isLeap: Bool, day: Int) -> GregorianDate? {
        guard case .known(let result) = provider.gregorian(lunarYear: year, month: month, isLeap: isLeap,
                                                          day: day, profile: Calendar2100Provider.profile) else { return nil }
        return result.date
    }
}
