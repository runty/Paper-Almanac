import Foundation
import TungShingDailyAlmanac

/// Search terms help locate an activity. Only the exact printed token is ever evaluated.
struct ActivityChoice: Identifiable, Hashable {
    let id: AlmanacActivity
    let name: String
    let traditional: String
    private let terms: [String]

    init(_ token: AlmanacActivity) {
        id = token
        let raw = token.rawValue
        name = ActivityPreference.labels[raw] ?? ActivityGlosses.table[raw] ?? raw
        traditional = raw.applyingTransform(StringTransform("Simplified-Traditional"), reverse: false) ?? raw
        var words = [name, raw, traditional, ActivityGlosses.table[raw] ?? ""]
        switch raw {
        case "嫁娶": words += ["marriage", "wedding", "結婚", "结婚"]
        case "纳采": words += ["marriage proposal", "propose", "engagement", "納采", "納採", "求婚", "訂婚", "订婚"]
        case "搬移", "入宅": words += ["moving", "搬家"]
        default: break
        }
        terms = words
    }

    func matches(_ query: String) -> Bool {
        query.split(whereSeparator: \.isWhitespace).allSatisfy { word in
            terms.contains { $0.localizedStandardContains(String(word)) }
        }
    }

    /// Lead with common plans, retaining even the less common activities omitted from the short printed lists.
    static let groups: [(title: String, choices: [Self])] = {
        let all = AlmanacActivity.vocabulary.map(Self.init).sorted { $0.name < $1.name }
        let featured = ["嫁娶", "纳采", "结婚姻", "入宅", "出行", "开市"]
        return [
            ("Common plans", featured.compactMap { raw in all.first { $0.id.rawValue == raw } }),
            ("More activities", all.filter { !featured.contains($0.id.rawValue) && !ActivityPreference.hidden.contains($0.id.rawValue) }),
            ("Unabridged almanac", all.filter { ActivityPreference.hidden.contains($0.id.rawValue) })
        ]
    }()
}

struct ActivitySearch: Hashable, Sendable {
    let activity: AlmanacActivity
    let start: GregorianYearMonth

    /// One rolling year, clipped at the final supported December.
    var months: [GregorianYearMonth] {
        (0..<12).compactMap { offset in
            let index = Int(start.month) - 1 + offset
            let year = Int(start.year) + index / 12
            guard year <= DailyAlmanacReader.lastDate.year else { return nil }
            return try? GregorianYearMonth(year: year, month: index % 12 + 1)
        }
    }

    struct Result: Identifiable, Sendable {
        let id: GregorianYearMonth
        var favorable: [GregorianDate] = []
        var avoid: [GregorianDate] = []
        var noStatement: [GregorianDate] = []
        var unavailable: [GregorianDate] = []

        mutating func record(_ date: GregorianDate, standing: AlmanacActivityStanding?) {
            switch standing {
            case .favorable: favorable.append(date)
            case .avoid, .avoidAll: avoid.append(date)
            case .noStatement: noStatement.append(date)
            case nil: unavailable.append(date)
            }
        }
    }

    @concurrent func evaluate(_ month: GregorianYearMonth) async throws -> Result {
        let reader = DailyAlmanacReader.bundled()
        var result = Result(id: month)
        for date in month.interval.dates {
            try Task.checkCancellation()
            switch try await reader.day(for: date) {
            case .ready(let day): result.record(date, standing: day.report.standing(for: activity))
            case .unavailable: result.record(date, standing: nil)
            }
        }
        return result
    }
}
