import SwiftUI
import TungShingDailyAlmanac

enum CalendarTool: Identifiable {
    case activitySearch, lunarConverter

    var id: Self { self }
    var title: String { self == .activitySearch ? "Find a date" : "Convert lunar date" }
}

/// The same ink, type and paper as the pad. Tong Sheng and Huangli are single-ink prints.
struct ToolPrint {
    let theme: DailyTheme

    var paper: Color { theme.widgetPaper }
    var ink: Color {
        switch theme {
        case .tungShing: PrintFace.green
        case .twinPillars, .editorialDay: Color(red: 0.16, green: 0.11, blue: 0.09)
        case .moon: MoonFace.ink
        case .fuji: FujiFace.ink
        case .tsukigoyomi: TsukigoyomiBoard.indigo
        case .lichViet: LichVietFace.green
        case .celestialAlmanac: CelestialFace.black
        default: theme.original?.ink ?? Ink.black
        }
    }
    var accent: Color {
        switch theme {
        case .moon: MoonFace.blue
        case .kinun: Kinun.seal
        case .tsukigoyomi: TsukigoyomiBoard.indigo
        case .celestialAlmanac: CelestialFace.blue
        default: theme.original?.accentRed ?? ResearchFace.vermilion
        }
    }
    var design: Font.Design {
        switch theme {
        case .tungShing, .editorialDay, .fuji, .moon: .default
        case .celestialAlmanac: .rounded
        default: .serif
        }
    }
    var rule: some View {
        VStack(spacing: 2) {
            Rectangle().frame(height: 0.75)
            if [.tungShing, .tongsheng, .huangli].contains(theme) {
                Rectangle().frame(height: 1.5)
            }
        }
    }

    @ViewBuilder func numeral(_ day: Int, size: CGFloat) -> some View {
        switch theme {
        case .tungShing: TungShingNumeral(day: day, size: size)
        case .koyomi:
            VStack(spacing: 1) {
                Text(verbatim: kanjiNumber(day)).font(Theme.mincho(size * 0.57))
                    .lineLimit(1).minimumScaleFactor(0.65)
                Text(verbatim: "(\(day))").font(.caption.monospacedDigit())
            }
        default: Text(verbatim: String(day)).font(.system(size: size * 0.88, weight: .black, design: .serif))
        }
    }
}

struct CalendarToolView: View {
    let tool: CalendarTool
    let theme: DailyTheme
    let dateLabel: String
    let close: () -> Void
    let showDay: (String) -> Void
    @State private var activity: ActivityChoice?
    @State private var query = ""
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var style: ToolPrint { ToolPrint(theme: theme) }

    var body: some View {
        VStack(spacing: 0) {
            masthead
            style.rule
            if let date = try? GregorianDate(label: dateLabel) {
                switch tool {
                case .activitySearch:
                    if let activity {
                        ActivityDates(activity: activity, date: date, style: style, showDay: showDay)
                    } else {
                        ActivityIndex(query: $query, style: style) { choice in
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { activity = choice }
                        }
                    }
                case .lunarConverter:
                    LunarConverter(date: date, style: style, showDay: showDay)
                }
            } else {
                ContentUnavailableView("Date unavailable", systemImage: "calendar")
            }
        }
        .fontDesign(style.design)
        .foregroundStyle(style.ink)
        .tint(style.ink)
        .background {
            style.paper
            PaperGrain(seed: 102, strength: theme.original?.grainStrength ?? 1)
        }
        .environment(\.colorScheme, .light)
        .presentationBackground(style.paper)
        .presentationDetents([.large])
    }

    private var masthead: some View {
        HStack(spacing: 10) {
            if activity != nil {
                Button {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { activity = nil }
                } label: {
                    Image(systemName: "chevron.backward").frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Choose another activity")
            } else if !typeSize.isAccessibilitySize {
                Text(verbatim: tool == .activitySearch ? (theme == .huangli ? "择日" : "擇日") : (theme == .huangli ? "农历" : "農曆"))
                    .font(.system(.headline, design: .serif, weight: .heavy))
                    .padding(5)
                    .overlay { Rectangle().strokeBorder(lineWidth: 1.3) }
                    .foregroundStyle(style.accent)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                if !typeSize.isAccessibilitySize {
                    Text(verbatim: activity.map { theme == .huangli ? $0.id.rawValue : $0.traditional } ?? theme.title.uppercased())
                        .font(.caption.bold()).tracking(1.5)
                }
                Text(verbatim: activity?.name ?? tool.title)
                    .font(typeSize.isAccessibilitySize ? .headline : .title2.bold())
                    .lineLimit(3).minimumScaleFactor(0.65)
            }
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Button(action: close) {
                Image(systemName: "xmark").font(.body.weight(.semibold))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Close").keyboardShortcut(.cancelAction)
        }
        .buttonStyle(.plain)
        .padding(.leading, activity == nil ? 20 : 6)
        .padding(.trailing, 8)
        .padding(.vertical, 14)
    }
}

/// Keep nearby years one tap away and let people jump straight to a decade.
struct CalendarYearOptions: View {
    @Binding var year: Int
    let years: [Int]

    var body: some View {
        let decades = Dictionary(grouping: years, by: { $0 / 10 })
        options(years.filter { abs($0 - year) <= 2 })
        Divider()
        ForEach(decades.keys.sorted(by: >), id: \.self) { key in
            if let values = decades[key], let first = values.first, let last = values.last {
                if first == last {
                    options(values)
                } else {
                    Menu {
                        options(values)
                    } label: {
                        Text(verbatim: "\(first)–\(last)")
                    }
                }
            }
        }
    }

    private func options(_ values: [Int]) -> some View {
        ForEach(values, id: \.self) { value in
            Button { year = value } label: {
                if value == year {
                    Label(String(value), systemImage: "checkmark")
                } else {
                    Text(verbatim: String(value))
                }
            }
        }
    }
}
