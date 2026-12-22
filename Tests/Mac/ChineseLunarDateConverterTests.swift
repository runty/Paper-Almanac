import Testing
import TungShingDailyAlmanac

struct ChineseLunarDateConverterTests {
    @Test func newYearAndLeapMonthConversions() async throws {
        let converter = try await ChineseLunarDateConverter.load()
        let cases = [
            ("2022-02-01", 2022, 1, false, 1),
            ("2033-11-22", 2033, 11, false, 1),
            ("2033-12-22", 2033, 11, true, 1),
            ("2034-01-19", 2033, 11, true, 29),
            ("2034-01-20", 2033, 12, false, 1),
            ("2034-02-19", 2034, 1, false, 1),
            ("2034-03-20", 2034, 2, false, 1),
        ]

        for (label, year, month, isLeap, day) in cases {
            let gregorian = try GregorianDate(label: label)
            let lunar = try LunarDate(lunarYearStartingGregorianYear: year, month: month, isLeapMonth: isLeap, day: day)
            #expect(converter.lunarDate(for: gregorian) == lunar)
            #expect(converter.gregorianDate(for: lunar) == gregorian)
        }

        let months = converter.months(in: 2033)
        #expect(months.map(\.number) == [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 11, 12])
        #expect(months.filter(\.isLeap).map(\.number) == [11])
        #expect(months.suffix(3).map(\.isLeap) == [false, true, false])
    }

    @Test func firstAndLastMonthsExposeOnlyCoveredDays() async throws {
        let converter = try await ChineseLunarDateConverter.load()
        #expect(converter.years == Array(1900...2100))
        #expect(converter.gregorianDomain.startInclusive.label == "1901-01-01")
        #expect(converter.gregorianDomain.endExclusive.label == "2101-01-01")

        let firstYear = converter.months(in: 1900)
        #expect(firstYear.map(\.number) == [11, 12])
        let firstMonth = try #require(firstYear.first)
        #expect(firstMonth.days == 11...29)
        #expect(converter.gregorianDate(year: 1900, month: 11, isLeap: false, day: 11)?.label == "1901-01-01")
        #expect(converter.gregorianDate(year: 1900, month: 11, isLeap: false, day: 10) == nil)

        let lastMonth = try #require(converter.months(in: 2100).last)
        #expect(lastMonth.number == 12)
        #expect(lastMonth.days == 1...1)
        #expect(converter.gregorianDate(year: 2100, month: 12, isLeap: false, day: 1)?.label == "2100-12-31")
        #expect(converter.gregorianDate(year: 2100, month: 12, isLeap: false, day: 2) == nil)

        let beforeDomain = try GregorianDate(label: "1900-12-31")
        #expect(converter.lunarDate(for: beforeDomain) == nil)
        #expect(converter.lunarDate(for: converter.gregorianDomain.endExclusive) == nil)
    }

    @Test func invalidLunarDatesHaveNoGregorianEquivalent() async throws {
        let converter = try await ChineseLunarDateConverter.load()
        #expect(converter.months(in: 2101).isEmpty)
        #expect(converter.gregorianDate(year: 2101, month: 1, isLeap: false, day: 1) == nil)
        #expect(converter.gregorianDate(year: 2022, month: 0, isLeap: false, day: 1) == nil)
        #expect(converter.gregorianDate(year: 2022, month: 2, isLeap: true, day: 1) == nil)
        #expect(converter.gregorianDate(year: 2022, month: 2, isLeap: false, day: 0) == nil)
        #expect(converter.gregorianDate(year: 2022, month: 2, isLeap: false, day: 30) == nil)
    }

    @Test func monthChoicesRoundTripAcrossTheEntireGregorianDomain() async throws {
        let converter = try await ChineseLunarDateConverter.load()
        var expected = converter.gregorianDomain.startInclusive
        for year in converter.years {
            for month in converter.months(in: year) {
                for day in month.days {
                    let lunar = try LunarDate(lunarYearStartingGregorianYear: year, month: month.number,
                                              isLeapMonth: month.isLeap, day: day)
                    guard converter.gregorianDate(for: lunar) == expected,
                          converter.lunarDate(for: expected) == lunar else {
                        Issue.record("Lunar day \(lunar) did not round trip with \(expected.label)")
                        return
                    }
                    expected = try expected.adding(days: 1)
                }
            }
        }
        #expect(expected == converter.gregorianDomain.endExclusive)
    }
}
