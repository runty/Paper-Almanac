import SwiftUI
import TungShingDailyAlmanac

struct ActivityDates: View {
    let activity: ActivityChoice
    let style: ToolPrint
    let showDay: (String) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var month: Int
    @State private var year: Int

    init(activity: ActivityChoice, date: GregorianDate, style: ToolPrint, showDay: @escaping (String) -> Void) {
        self.activity = activity
        self.style = style
        self.showDay = showDay
        _month = State(initialValue: Int(date.month))
        _year = State(initialValue: Int(date.year))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                if !typeSize.isAccessibilitySize { Text("From").font(.subheadline) }
                Menu {
                    Picker("First month", selection: $month) {
                        ForEach(1...12, id: \.self) { index in
                            Text(verbatim: monthNamesEN[index].capitalized).tag(index)
                        }
                    }
                } label: {
                    let name = monthNamesEN[month].capitalized
                    startLabel(typeSize.isAccessibilitySize ? String(name.prefix(3)) : name)
                }
                .accessibilityLabel("First month").accessibilityValue(monthNamesEN[month].capitalized)
                Menu {
                    let range = Int(DailyAlmanacReader.firstDate.year)...Int(DailyAlmanacReader.lastDate.year)
                    CalendarYearOptions(year: $year, years: Array(range))
                } label: {
                    startLabel(String(year))
                }
                .accessibilityLabel("First year").accessibilityValue(String(year))
            }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
            .padding(.vertical, 4).frame(minHeight: 48)

            if let start = try? GregorianYearMonth(year: year, month: month) {
                let search = ActivitySearch(activity: activity.id, start: start)
                ActivityYear(search: search, style: style, showDay: showDay) { year += 1 }
                    .id(search)
            }
        }
    }

    private func startLabel(_ title: String) -> some View {
        HStack(spacing: 5) {
            Text(verbatim: title).font(.headline).lineLimit(1)
            Image(systemName: "chevron.down").font(.caption.bold())
        }.frame(minHeight: 44).contentShape(Rectangle())
    }
}

/// Publish only complete months. Changing the start date replaces this view and cancels its scan.
private struct ActivityYear: View {
    let search: ActivitySearch
    let style: ToolPrint
    let showDay: (String) -> Void
    let nextYear: () -> Void
    @State private var results: [ActivitySearch.Result] = []
    @State private var failed = false

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 20) {
                ForEach(results) { result in
                    ActivityMonth(result: result, style: style, showDay: showDay)
                }
                if failed {
                    Text("Couldn’t check the remaining dates.")
                } else if results.count < search.months.count {
                    ProgressView("Checking dates…").padding()
                } else if search.start.year < DailyAlmanacReader.lastDate.year {
                    Button("Next year", systemImage: "arrow.down", action: nextYear)
                        .buttonStyle(.plain).frame(minHeight: 44)
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 20)
        }
        .task {
            do {
                for month in search.months.dropFirst(results.count) {
                    let result = try await search.evaluate(month)
                    try Task.checkCancellation()
                    results.append(result)
                }
            } catch is CancellationError {
                return
            } catch {
                failed = true
            }
        }
    }
}

private struct ActivityMonth: View {
    let result: ActivitySearch.Result
    let style: ToolPrint
    let showDay: (String) -> Void
    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 32
    @ScaledMetric(relativeTo: .caption) private var column: CGFloat = 49

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    Text(verbatim: String(result.id.year))
                    Spacer()
                    Text(verbatim: monthNamesEN[Int(result.id.month)]).tracking(1)
                    Spacer()
                    Text(verbatim: kanjiNumber(Int(result.id.month)) + "月")
                        .accessibilityHidden(true)
                }
                Text(verbatim: monthNamesEN[Int(result.id.month)].capitalized + " " + String(result.id.year))
            }.frame(maxWidth: .infinity)
            .font(.headline.bold())
            .padding(.horizontal, 12).padding(.vertical, 9)
            .foregroundStyle(style.paper).background(style.ink)
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)

            dates("宜", "Do", result.favorable, ink: style.ink)
            Rectangle().fill(style.ink.opacity(0.4)).frame(height: 0.6)
            dates("忌", "Avoid", result.avoid, ink: style.accent)

            if !result.unavailable.isEmpty {
                dates("?", "Couldn’t check", result.unavailable, ink: style.ink)
            }
            if !result.noStatement.isEmpty {
                DisclosureGroup {
                    dateGrid(result.noStatement, verdict: "No guidance", ink: style.ink)
                } label: {
                    Text("No guidance (\(result.noStatement.count))")
                        .font(.subheadline)
                }
                .frame(minHeight: 44)
                .padding(.horizontal, 12)
                .background(style.ink.opacity(0.05))
            }
            style.rule
        }
    }

    private func dates(_ mark: String, _ title: String, _ days: [GregorianDate], ink: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(verbatim: mark).font(.system(.headline, design: .serif, weight: .bold))
                    .padding(5)
                    .background {
                        if mark == "宜" { Circle().fill(ink) } else { Rectangle().strokeBorder(ink, lineWidth: 1) }
                    }
                    .foregroundStyle(mark == "宜" ? style.paper : ink)
                    .accessibilityHidden(true)
                Text(verbatim: title).font(.headline).layoutPriority(1)
                Spacer(minLength: 0)
                let count = days.count == 1 ? "1 day" : "\(days.count) days"
                ViewThatFits(in: .horizontal) {
                    Text(verbatim: count)
                    Text(verbatim: String(days.count))
                }
                .accessibilityLabel(count)
                .font(.subheadline.weight(.medium))
            }
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            if !days.isEmpty { dateGrid(days, verdict: title, ink: ink) }
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 8).padding(.vertical, 11)
    }

    private func dateGrid(_ days: [GregorianDate], verdict: String, ink: Color) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: max(44, column)), spacing: 2)], spacing: 6) {
            ForEach(days, id: \.self) { date in
                Button { showDay(date.label) } label: {
                    VStack(spacing: 4) {
                        Text(verbatim: String(weekdayNamesEN[date.weekdaySunday0 + 1].prefix(3)))
                            .font(.caption.bold())
                        style.numeral(Int(date.day), size: size)
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("result-" + date.label)
                .accessibilityLabel(verdict + ", " + date.printedDate)
                .accessibilityHint("Show this day on the calendar")
            }
        }.foregroundStyle(ink)
    }
}

extension GregorianDate {
    var printedDate: String {
        weekdayNamesEN[weekdaySunday0 + 1].capitalized + ", " + monthNamesEN[Int(month)].capitalized
            + " " + String(day) + ", " + String(year)
    }
}
