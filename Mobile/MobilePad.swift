import SwiftUI

struct MobilePad: View {
    @ObservedObject var store: PadStore
    let theme: DailyTheme
    let calendarLayout: Bool
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    let pageScale: CGFloat
    @Environment(\.displayScale) private var displayScale
    @Environment(\.scenePhase) private var scenePhase
    @State private var anchor = MobilePaperAnchor()
    @State private var paper: MetalPaperScene?
    @State private var falling: MetalPaperScene?
    @State private var fallingDestination: String?
    @State private var grip: PaperGrip?
    @State private var seam = PaperSeam()
    @State private var intent: DragIntent?
    @GestureState private var fingerDown = false

    private enum DragIntent { case tear, consumed }

    var body: some View {
        ZStack(alignment: .top) {
            if theme == .kinun {
                FujiPaperStack(remainingFraction: store.remainingFraction, paper: Kinun.paper, edge: Kinun.gold)
            } else if theme == .fuji || theme == .tsukigoyomi {
                FujiPaperStack(remainingFraction: store.remainingFraction)
            } else {
                PadStack(remainingFraction: store.remainingFraction, theme: theme.original ?? .tongsheng)
            }
            if paper != nil, store.canTear {
                SheetView(sheet: store.next, theme: theme, calendarLayout: calendarLayout)
                    .allowsHitTesting(false).accessibilityHidden(true)
                    .offset(y: Metrics.pageTopInset)
            }
            ZStack {
                face.opacity(paper == nil ? 1 : 0)
                if paper != nil {
                    face.mask(StubShape(seed: tearSeed(for: store.tornCount)))
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
                .background { PaperAnchorView(anchor: anchor).allowsHitTesting(false) }
                .overlayPreferenceValue(DayNumberBounds.self) { anchor in
                    if let anchor {
                        GeometryReader { geometry in
                            let bounds = geometry[anchor]
                            Color.clear
                                .frame(width: bounds.width, height: bounds.height)
                                .contentShape(Rectangle())
                                .onTapGesture { store.today() }
                                .position(x: bounds.midX, y: bounds.midY)
                        }
                    }
                }
                .offset(y: Metrics.pageTopInset)
            if store.tornCount > 0 {
                PadStubs(tornCount: store.tornCount, theme: theme.original ?? .tongsheng, stock: theme == .kinun ? Kinun.paper : nil)
                    .offset(y: Metrics.pageTopInset)
            }
        }
        .frame(width: 310, height: 418, alignment: .top)
        .overlay(alignment: .top) { ThemeBinding(theme: theme).allowsHitTesting(false) }
        .shadow(color: .black.opacity(0.17), radius: 5, y: 3)
        .contentShape(Rectangle()).simultaneousGesture(drag)
        .accessibilityElement(children: .ignore).accessibilityLabel(accessibleReading)
        .accessibilityIdentifier("daily-sheet-" + store.top.label + (store.top.page == nil ? "-pending" : ""))
        .accessibilityHint("Activate to return to today. Use the Actions rotor to browse days.")
        .accessibilityAction { store.today() }
        .activityListActions(store: store, enabled: theme.offersActivityLists)
        .accessibilityAction(named: "Today") { store.today() }
        .accessibilityAction(named: "Previous day") { store.step(-1) }
        .accessibilityAction(named: "Next day") { store.step(1) }
        .accessibilityAction(named: "Tear to next day") { store.tear() }
        .onAppear { if !reducedMotion { MetalPaperScene.prepare() } }
        .onChange(of: store.top.label) {
            if intent == .tear { intent = .consumed }
            clearHeldSheet()
            seam = PaperSeam()
            if fallingDestination != store.top.label { clearFallingSheet() }
        }
        .onChange(of: theme) { cancelInteraction(); seam = PaperSeam() }
        .onChange(of: calendarLayout) { cancelInteraction() }
        .onChange(of: pageScale) { cancelInteraction() }
        .onChange(of: reducedMotion) { cancelInteraction() }
        .onChange(of: scenePhase) { if scenePhase != .active { cancelInteraction() } }
        .onDisappear { cancelInteraction() }
        .onChange(of: fingerDown) {
            if !fingerDown, intent != nil {
                if intent == .tear { settle() }
                intent = nil
            }
        }
    }

    private var accessibleReading: String {
        guard let page = store.top.page else { return store.top.description }
        if !theme.offersActivityLists { return store.top.description(for: theme, calendarLayout: calendarLayout) }
        let term = page.report.termOnDate ?? page.report.nextTerm
        let prefix = page.report.termOnDate == nil ? "Next solar term" : "Solar term"
        return [page.report.weekdayLabel, page.report.lunarMonthLabel + page.report.lunarDayLabel,
                page.holiday?.english, prefix + ", " + termName(term) + ", " + term.date.label,
                store.top.description(for: theme, calendarLayout: calendarLayout)].compactMap { $0 }.joined(separator: ". ")
    }

    private var face: SheetView {
        SheetView(sheet: store.top, theme: theme, calendarLayout: calendarLayout)
    }

    private var printedPaper: CGRect {
        CGRect(x: (310 - Metrics.pageW) / 2, y: Metrics.bindingH, width: Metrics.pageW,
               height: Metrics.pageTopInset + Metrics.pageH - Metrics.bindingH)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 7, coordinateSpace: .local)
            .updating($fingerDown) { _, down, _ in down = true }
            .onChanged { value in
                if intent == nil {
                    let start = value.startLocation
                    guard printedPaper.contains(start), store.canTear else {
                        intent = .consumed
                        return
                    }
                    intent = .tear
                    clearHeldSheet()
                    clearFallingSheet()
                    let seed = tearSeed(for: store.tornCount)
                    let handle = PaperGrip(at: sheetPoint(start), seed: seed, seam: seam)
                    grip = handle
                    if !reducedMotion, let image = Snapshot.cgImage(of: face, scale: displayScale * pageScale) {
                        paper = anchor.begin(image: image, seed: seed, grip: handle, theme: theme)
                    }
                }
                if intent == .tear { grip?.move(value.translation) }
            }
            .onEnded { value in
                defer { intent = nil }
                guard intent == .tear, let grip else { return }
                grip.move(value.translation)
                guard store.canTear, grip.pull.seam.detached else { settle(); return }
                self.grip = nil
                if let paper {
                    self.paper = nil
                    falling = paper
                    fallingDestination = store.next.label
                    paper.drop(velocity: value.velocity) {
                        falling = nil
                        fallingDestination = nil
                    }
                }
                store.tear()
            }
    }

    private func sheetPoint(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x - printedPaper.minX, y: point.y - Metrics.pageTopInset)
    }

    private func settle() {
        if let partial = grip?.pull.seam, !partial.detached { seam = partial }
        grip = nil
        paper?.settle { paper = nil }
    }

    private func clearHeldSheet() {
        grip = nil
        paper?.close()
        paper = nil
    }

    private func clearFallingSheet() {
        falling?.close()
        falling = nil
        fallingDestination = nil
    }

    private func cancelInteraction() {
        if intent != nil { intent = .consumed }
        clearHeldSheet()
        clearFallingSheet()
    }
}

// Convert the actual printed face into its containing window's coordinates.
// This tracks the theme's binding, safe areas and iPad window size.
@MainActor private final class MobilePaperAnchor {
    weak var marker: UIView?

    func begin(image: CGImage, seed: UInt64, grip: PaperGrip, theme: DailyTheme) -> MetalPaperScene? {
        guard let marker, let window = marker.window else { return nil }
        let rect = marker.convert(marker.bounds, to: window)
        guard rect.width > 0, let scene = MetalPaperScene(image: image, seed: seed, grip: grip,
                scale: rect.width / Metrics.pageW,
                canvas: window.bounds.size, sheetOrigin: rect.origin, theme: theme) else { return nil }
        let view = scene.view
        view.frame = window.bounds
        view.accessibilityElementsHidden = true
        window.addSubview(view)
        scene.start { view.removeFromSuperview() }
        return scene
    }
}

private struct PaperAnchorView: UIViewRepresentable {
    let anchor: MobilePaperAnchor

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        anchor.marker = view
        return view
    }

    func updateUIView(_ view: UIView, context: Context) { anchor.marker = view }
}
