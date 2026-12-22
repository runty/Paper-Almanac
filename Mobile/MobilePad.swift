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
    private var seam: PaperSeam { store.seam }
    @State private var intent: DragIntent?
    @GestureState private var fingerDown = false

    private enum DragIntent { case tear, consumed }

    private var pad: some View {
        ZStack(alignment: .top) {
            if theme == .kinun {
                FujiPaperStack(remainingFraction: store.remainingFraction, paper: Kinun.paper, edge: Kinun.gold)
            } else if theme == .fuji || theme == .tsukigoyomi {
                FujiPaperStack(remainingFraction: store.remainingFraction)
            } else {
                PadStack(remainingFraction: store.remainingFraction, theme: theme.original ?? .tongsheng)
            }
            if (paper != nil || seam.broken > 0), store.canTear {
                SheetView(sheet: store.next, theme: theme, calendarLayout: calendarLayout)
                    .allowsHitTesting(false).accessibilityHidden(true)
                    .offset(y: Metrics.pageTopInset)
            }
            PaperLeafSurface(seed: tearSeed(for: store.tornCount), seam: seam, stock: theme.widgetPaper, simulating: paper != nil) {
                face
            }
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
        .paperShadow(PaperLighting.mobilePad)
        .background { PaperAnchorView(anchor: anchor).allowsHitTesting(false) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore).accessibilityLabel(accessibleReading)
        .accessibilityIdentifier("daily-sheet-" + store.top.label + (store.top.page == nil ? "-pending" : ""))
        .accessibilityHint("Activate to return to today. Use the Actions rotor to browse days.")
        .accessibilityAction { store.today() }
        .activityListActions(store: store, enabled: theme.showsActivityLists(calendarLayout: calendarLayout))
        .accessibilityAction(named: "Today") { store.today() }
        .accessibilityAction(named: "Previous day") { store.step(-1) }
        .accessibilityAction(named: "Next day") { store.step(1) }
        .accessibilityAction(named: "Tear to next day") { store.tear() }
    }

    // The recognizer needs real space beyond the pad for the tilted corners.
    // Keep its frame fixed throughout a pull. Only the initial touch is tested
    // against the curved leaf, in the original pad's coordinate space.
    private static let overhang: CGFloat = 120

    var body: some View {
        pad
            .background(alignment: .top) {
                Color.clear
                    .frame(width: 310 + 2 * Self.overhang, height: 418 + Self.overhang)
                    .contentShape(Rectangle())
                    .accessibilityHidden(true)
            }
            .simultaneousGesture(drag)
            .onAppear { if !reducedMotion { MetalPaperScene.prepare() } }
            .onChange(of: store.top.label) {
                if intent == .tear { intent = .consumed }
                clearHeldSheet()
                if fallingDestination != store.top.label { clearFallingSheet() }
            }
            .onChange(of: store.tornCount) { if grip != nil || paper != nil { cancelInteraction() } }
            .onChange(of: theme) { cancelInteraction() }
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
        if !theme.showsActivityLists(calendarLayout: calendarLayout) { return store.top.description(for: theme, calendarLayout: calendarLayout) }
        let term = page.report.termOnDate ?? page.report.nextTerm
        let prefix = page.report.termOnDate == nil ? "Next solar term" : "Solar term"
        return [page.report.weekdayLabel, page.report.lunarMonthLabel + page.report.lunarDayLabel,
                page.holiday?.english, prefix + ", " + termName(term) + ", " + term.date.label,
                store.top.description(for: theme, calendarLayout: calendarLayout)].compactMap { $0 }.joined(separator: ". ")
    }

    private var face: SheetView {
        SheetView(sheet: store.top, theme: theme, calendarLayout: calendarLayout)
    }

    private static let sheetFrame = CGRect(x: (310 - Metrics.pageW) / 2, y: Metrics.pageTopInset,
                                           width: Metrics.pageW, height: Metrics.pageH)

    private func gripPoint(_ start: CGPoint) -> CGPoint? {
        let point = CGPoint(x: start.x - Self.sheetFrame.minX, y: start.y - Self.sheetFrame.minY)
        let pose = PaperHang(seam)
        if pose.contains(point) { return point }
        guard seam.broken > 0 else { return nil }

        // A fingertip can straddle the torn edge. Snap a near miss onto the
        // stock without letting the exposed page underneath take the drag.
        let local = pose.materialPoint(point)
        let nearest = pose.position(CGPoint(x: min(Metrics.pageW, max(0, local.x)),
                                            y: min(Metrics.pageH, max(Metrics.tearY, local.y))))
        return hypot(point.x - nearest.x, point.y - nearest.y) * pageScale <= 14 ? nearest : nil
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 7, coordinateSpace: .local)
            .updating($fingerDown) { _, down, _ in down = true }
            .onChanged { value in
                if intent == nil {
                    guard let start = gripPoint(value.startLocation), store.canTear else {
                        intent = .consumed
                        return
                    }
                    intent = .tear
                    clearHeldSheet()
                    clearFallingSheet()
                    let seed = tearSeed(for: store.tornCount)
                    let handle = PaperGrip(at: start, sheetNumber: store.tornCount, seam: seam)
                    grip = handle
                    if !reducedMotion { startAnimation(for: handle, seed: seed) }
                }
                if intent == .tear, let grip { move(grip, by: value.translation) }
            }
            .onEnded { value in
                defer { intent = nil }
                guard intent == .tear, let grip else { return }
                move(grip, by: value.translation)
                guard store.canTear, grip.pull.seam.detached else { settle(); return }
                self.grip = nil
                if let paper {
                    self.paper = nil
                    falling = paper
                    fallingDestination = store.next.label
                    paper.drop(velocity: value.velocity) { [weak paper] in
                        guard falling === paper else { return }
                        falling = nil
                        fallingDestination = nil
                    }
                }
                store.tear(onSheet: grip.sheetNumber)
            }
    }

    private func startAnimation(for handle: PaperGrip, seed: UInt64) {
        guard let image = Snapshot.cgImage(of: LoosePaper(seed: seed) { face }, scale: displayScale * pageScale) else { return }
        paper = anchor.begin(in: Self.sheetFrame, image: image, seed: seed, grip: handle, theme: theme)
        guard paper == nil else { return }
        // Window attachment and the first drawable can lag a layout pass.
        // Leave the SwiftUI leaf visible and retry only for this same grab.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(34))
            guard self.grip === handle, paper == nil, !handle.pull.seam.detached else { return }
            paper = anchor.begin(in: Self.sheetFrame, image: image, seed: seed, grip: handle, theme: theme)
        }
    }

    private func move(_ grip: PaperGrip, by translation: CGSize) {
        grip.move(translation)
        if let paper, !paper.refreshForTouch() {
            paper.close()
            self.paper = nil
            if !grip.pull.seam.detached { startAnimation(for: grip, seed: tearSeed(for: grip.sheetNumber)) }
        }
        if seam != grip.pull.attachedSeam { store.recordTear(grip.pull.attachedSeam, onSheet: grip.sheetNumber) }
    }

    private func settle() {
        grip = nil
        guard let paper else { return }
        paper.settle { [weak paper] in
            if self.paper === paper { self.paper = nil }
        }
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

    func begin(in sheet: CGRect, image: CGImage, seed: UInt64, grip: PaperGrip, theme: DailyTheme) -> MetalPaperScene? {
        guard let marker, let window = marker.window else { return nil }
        let rect = marker.convert(sheet, to: window)
        guard !window.bounds.isEmpty, !rect.isEmpty, rect.intersects(window.bounds),
              let scene = MetalPaperScene(image: image, seed: seed, grip: grip,
                scale: rect.width / Metrics.pageW,
                canvas: window.bounds.size, sheetOrigin: rect.origin, theme: theme) else { return nil }
        let view = scene.view
        view.frame = window.bounds
        view.accessibilityElementsHidden = true
        window.addSubview(view)
        scene.start { view.removeFromSuperview() }
        guard scene.refreshForTouch() else {
            scene.close()
            return nil
        }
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
