import Testing
import TungShingDailyAlmanac

struct ActivitySearchTests {
    @Test func pickerCoversTheExactVocabularyOnce() {
        let choices = ActivityChoice.groups.flatMap(\.choices)
        #expect(choices.count == AlmanacActivity.vocabulary.count)
        #expect(Set(choices.map(\.id)) == Set(AlmanacActivity.vocabulary))
        #expect(choices.filter { $0.matches(" Wedding ") }.map(\.id) == [.jiaQu])
        for query in ["proposal", "marriage proposal", "get engaged", "納采", "納採", "纳采", "求婚"] {
            #expect(choices.filter { $0.matches(query) }.map(\.id.rawValue) == ["纳采"])
        }
    }

    @Test func rollingYearRespectsCalendarEdges() throws {
        let first = ActivitySearch(activity: .jiaQu, start: try GregorianYearMonth(year: 1901, month: 1))
        #expect(first.months.first?.firstDay == DailyAlmanacReader.firstDate)
        let leap = ActivitySearch(activity: .jiaQu, start: try GregorianYearMonth(year: 2023, month: 12))
        #expect(leap.months.count == 12)
        #expect(leap.months[2].daysInMonth == 29)
        #expect(leap.months.last?.lastDay.label == "2024-11-30")
        let last = ActivitySearch(activity: .jiaQu, start: try GregorianYearMonth(year: 2100, month: 11))
        #expect(last.months.count == 2)
        #expect(last.months.last?.lastDay == DailyAlmanacReader.lastDate)
    }

    @Test func monthAgreesWithEveryPrintedReport() async throws {
        let month = try GregorianYearMonth(year: 2026, month: 11)
        let results = try await ActivitySearch(activity: .jiaQu, start: month).evaluate(month)
        let pages = try await DayReader.load(month.interval.dates.map(\.label))
        #expect(results.favorable == pages.filter { $0.recommended.allLines.contains("Get married") }.map(\.date))
        #expect(results.avoid == pages.filter { $0.avoided.allLines.contains("Get married") || $0.avoided.allLines == ["Avoid all activities"] }.map(\.date))
        #expect(!results.favorable.isEmpty && !results.avoid.isEmpty && !results.noStatement.isEmpty)
        #expect(results.unavailable.isEmpty)
        #expect((results.favorable + results.avoid + results.noStatement).sorted() == month.interval.dates)
    }

    @Test func missingVerdictIsSeparateFromSilenceAndGlobalAvoidance() throws {
        let month = try GregorianYearMonth(year: 2026, month: 1)
        var results = ActivitySearch.Result(id: month)
        let dates = month.interval.dates
        results.record(dates[0], standing: nil)
        results.record(dates[1], standing: .noStatement)
        results.record(dates[2], standing: .avoidAll)
        #expect(results.unavailable == [dates[0]])
        #expect(results.noStatement == [dates[1]])
        #expect(results.avoid == [dates[2]])
        #expect(results.favorable.isEmpty)
    }
}

extension ActivitySearchTests {
    @Test func searchFollowsThePrintedActivityPanels() {
        let always: Set<DailyTheme> = [.tungShing, .editorialDay, .twinPillars]
        let switchable: Set<DailyTheme> = [.showa, .koyomi, .huangli, .tongsheng]
        for theme in DailyTheme.allCases {
            #expect(theme.showsActivityLists(calendarLayout: false) == always.union(switchable).contains(theme))
            #expect(theme.showsActivityLists(calendarLayout: true) == always.contains(theme))
        }
    }
}
