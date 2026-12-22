import SwiftUI

struct ActivityIndex: View {
    @Binding var query: String
    @Environment(\.dynamicTypeSize) private var typeSize
    let style: ToolPrint
    let select: (ActivityChoice) -> Void

    var body: some View {
        let sections = ActivityChoice.groups.map { group in
            (title: group.title, choices: group.choices.filter { $0.matches(query) })
        }.filter { !$0.choices.isEmpty }
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.title3).accessibilityHidden(true)
                let prompt = Text(typeSize.isAccessibilitySize ? "Search" : "Search activities")
                    .foregroundStyle(style.ink.opacity(0.73))
                TextField("Search activities", text: $query, prompt: prompt)
                    .textFieldStyle(.plain).autocorrectionDisabled()
                    .accessibilityIdentifier("activity-query")
                    .onSubmit { if sections.count == 1, sections[0].choices.count == 1 { select(sections[0].choices[0]) } }
                if !query.isEmpty {
                    Button("Clear search", systemImage: "xmark.circle.fill") { query = "" }
                        .labelStyle(.iconOnly).buttonStyle(.plain).frame(minWidth: 44, minHeight: 44)
                }
            }
            .padding(.leading, 12).frame(minHeight: 44)
            .background(style.ink.opacity(0.055))
            .overlay { Rectangle().strokeBorder(style.ink.opacity(0.35), lineWidth: 0.75) }
            .padding(.horizontal, 20).padding(.vertical, 14)

            if sections.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(sections, id: \.title) { section in
                            Text(verbatim: section.title.uppercased())
                                .font(.caption.bold()).tracking(1.2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 7).padding(.horizontal, 10)
                                .foregroundStyle(style.paper).background(style.ink)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(section.choices) { choice in
                                Button { select(choice) } label: {
                                    HStack(spacing: 12) {
                                        let layout = typeSize.isAccessibilitySize
                                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                            : AnyLayout(HStackLayout(spacing: 12))
                                        layout {
                                            Text(verbatim: choice.name).font(.body.weight(.medium))
                                            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                                            Text(verbatim: style.theme == .huangli ? choice.id.rawValue : choice.traditional)
                                                .font(.system(.subheadline, design: .serif, weight: .semibold))
                                                .foregroundStyle(style.accent)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .multilineTextAlignment(.leading)
                                        Image(systemName: "chevron.forward").font(.caption.weight(.semibold))
                                    }
                                    .padding(.vertical, 9).padding(.horizontal, 6)
                                    .frame(minHeight: 46).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("activity-" + choice.id.rawValue)
                                Rectangle().fill(style.ink.opacity(0.25)).frame(height: 0.5)
                            }
                            Color.clear.frame(height: 16)
                        }
                    }.padding(.horizontal, 20)
                }
                .scrollDismissesKeyboard(.interactively)
                .id(query)
            }
        }
    }
}
