import SwiftUI
import TungShingDailyAlmanac

struct LunarConverter: View {
    let date: GregorianDate
    let style: ToolPrint
    let showDay: (String) -> Void
    @State private var selection: LunarSelection?
    @State private var failed = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var numeralSize: CGFloat = 86

    var body: some View {
        ScrollView {
            if let selection = Binding($selection) {
                let value = selection.wrappedValue
                VStack(spacing: 0) {
                    Text("Chinese lunar date").font(.headline).accessibilityAddTraits(.isHeader)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 10)
                    field("Year") {
                        Menu {
                            CalendarYearOptions(year: selection.year, years: value.calendar.years)
                        } label: {
                            HStack(spacing: 6) {
                                Text(verbatim: String(value.year))
                                Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold))
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
                        .accessibilityLabel("Year").accessibilityValue(String(value.year))
                        .accessibilityIdentifier("lunar-year")
                    }
                    Divider()
                    field("Month") {
                        Picker("Month", selection: selection.month) {
                            ForEach(value.months, id: \.self) { month in
                                Text(verbatim: monthTitle(month)).tag(month)
                            }
                        }.labelsHidden().accessibilityIdentifier("lunar-month")
                    }
                    Divider()
                    field("Day") {
                        Picker("Day", selection: selection.day) {
                            ForEach(value.month.days, id: \.self) { day in
                                Text(verbatim: "\(day) · " + UpstreamTables.lunarDayNames[day - 1]).tag(day)
                            }
                        }.labelsHidden().accessibilityIdentifier("lunar-day")
                    }

                    style.rule.padding(.top, 16)
                    if let result = value.result {
                        Text("Gregorian date").font(.subheadline.bold()).textCase(.uppercase).tracking(1.2)
                            .padding(.vertical, 7)
                            .frame(maxWidth: .infinity).foregroundStyle(style.paper).background(style.ink)
                        VStack(spacing: 8) {
                            Text(verbatim: weekdayNamesEN[result.weekdaySunday0 + 1]).font(.headline).tracking(1.4)
                            style.numeral(Int(result.day), size: numeralSize)
                            Text(verbatim: monthNamesEN[Int(result.month)].capitalized + " " + String(result.year))
                                .font(.title2.bold())
                        }
                        .foregroundStyle(style.accent).padding(.vertical, 20)
                        .accessibilityElement(children: .ignore).accessibilityLabel(result.printedDate)
                        .accessibilityIdentifier("gregorian-" + result.label)
                        Button { showDay(result.label) } label: {
                            Label("Show on calendar", systemImage: "calendar")
                                .font(.headline).padding(.horizontal, 20).padding(.vertical, 12)
                                .frame(minHeight: 44)
                                .foregroundStyle(style.paper).background(style.ink)
                        }
                        .buttonStyle(.plain).keyboardShortcut(.defaultAction)
                    } else {
                        Text("This date is outside the calendar’s range.").padding()
                    }
                    Text("Hong Kong time (UTC+8) · 1901–2100")
                        .font(.footnote).padding(.top, 18).multilineTextAlignment(.center)
                }
                .pickerStyle(.menu)
                .padding(22)
            } else if failed {
                ContentUnavailableView("Lunar calendar unavailable", systemImage: "calendar")
            } else {
                ProgressView("Opening the lunar calendar…").padding()
            }
        }
        .task {
            guard selection == nil else { return }
            do {
                let calendar = try await ChineseLunarDateConverter.load()
                selection = LunarSelection(calendar: calendar, date: date)
                failed = selection == nil
            } catch is CancellationError {
                return
            } catch {
                failed = true
            }
        }
    }

    private func field(_ title: String, @ViewBuilder picker: () -> some View) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        return layout {
            Text(verbatim: title).accessibilityHidden(true)
            if !typeSize.isAccessibilitySize { Spacer() }
            picker().fixedSize(horizontal: true, vertical: false)
        }
        .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
    }

    private func monthTitle(_ month: ChineseLunarDateConverter.Month) -> String {
        let label = (month.isLeap ? "闰" : "") + UpstreamTables.lunarMonthNames[month.number - 1]
        let script = style.theme == .huangli ? label : label.replacing("闰", with: "閏").replacing("腊", with: "臘")
        return (month.isLeap ? "Leap " : "") + String(month.number) + " · " + script
    }
}

/// Changing one field never leaves another pointing to a nonexistent month or day.
private struct LunarSelection {
    let calendar: ChineseLunarDateConverter
    var year: Int {
        didSet {
            let choices = months
            let sameNumber = choices.filter { $0.number == month.number }
            if let next = sameNumber.first(where: { $0.isLeap == month.isLeap }) ?? sameNumber.first ?? choices.first {
                month = next
            }
        }
    }
    var month: ChineseLunarDateConverter.Month {
        didSet { day = min(max(day, month.days.lowerBound), month.days.upperBound) }
    }
    var day: Int

    init?(calendar: ChineseLunarDateConverter, date: GregorianDate) {
        guard let lunar = calendar.lunarDate(for: date) else { return nil }
        let year = Int(lunar.lunarYearStartingGregorianYear)
        guard let month = calendar.months(in: year).first(where: {
            $0.number == lunar.month && $0.isLeap == lunar.isLeapMonth
        }) else { return nil }
        self.calendar = calendar
        self.year = year
        self.month = month
        day = Int(lunar.day)
    }

    var months: [ChineseLunarDateConverter.Month] { calendar.months(in: year) }
    var result: GregorianDate? {
        calendar.gregorianDate(year: year, month: month.number, isLeap: month.isLeap, day: day)
    }
}
