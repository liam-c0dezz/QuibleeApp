import SwiftUI
import QuibleeCore

/// The home of the app: a mind map of the reels you send and the plans they became.
///
/// In plain logic:
/// - The map: "Reels you send" on the left, each reel to its right, then its plan's steps,
///   or a dashed "Turn this into a plan" node when it has no plan yet.
/// - Top bar: today's count (opens Today), then Progress, zoom out, zoom in, Settings.
///   Bottom: "Add a reel". Quib is never on this screen.
/// - With no reels yet, the "Send your first reel" pop-up covers the map and cannot be closed.
/// - Every sheet opens from here, one at a time (see `MapSheet`); the quiz is a full-screen
///   cover (the quiz opens the plan-ready sheet itself once a plan is written).
@MainActor
struct HomeScreen: View {
    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var sheet: MapSheet?
    @State private var cover: ReelSelection?
    @State private var queued: MapRoute?
    @State private var presented: MapSheet?
    @State private var camera: MindMapCamera?
    @State private var landingId: UUID?
    @State private var savedReelId: UUID?
    @State private var unlockedReelId: UUID?

    private static let fitInsets = EdgeInsets(top: 96, leading: 20, bottom: 120, trailing: 20)
    private static let planAskDelay: UInt64 = 900_000_000

    init() {}

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                MindMapCanvas(
                    layout: MindMapLayout(reels: app.visibleReels, app: app),
                    camera: $camera,
                    landingId: landingId,
                    areaTitle: { reel in app.area(id: reel.areaId)?.title },
                    fitInsets: Self.fitInsets,
                    onTap: tap
                )
                .ignoresSafeArea()
                chrome(viewport: proxy.size)
                if needsFirstReel {
                    FirstReelPopup(onPaste: { open(.capture, haptic: .navigate) })
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                        .zIndex(2)
                }
            }
        }
        .animation(QMotion.reduced(QMotion.heavy, reduceMotion: reduceMotion), value: needsFirstReel)
        .sheet(item: sheetBinding, onDismiss: sheetClosed) { current in
            MapSheetContent(
                sheet: current,
                onSaved: { reel in savedReelId = reel.id },
                onClose: { sheet = nil },
                onOpenProgress: {
                    // The focus sheet is closing itself; Progress opens once it has gone.
                    queued = .sheet(.progress)
                    sheet = nil
                },
                onUnlocked: paywallUnlocked
            )
        }
        .fullScreenCover(item: coverBinding, onDismiss: coverClosed) { selection in
            QuizFlow(reelId: selection.id)
        }
        .onAppear(perform: clearStaleMoments)
        .onChange(of: app.quizReelId) { _, reelId in quizChanged(reelId) }
        .onChange(of: app.paywallContext) { _, context in paywallChanged(context) }
        .onChange(of: app.visibleReels.map(\.id)) { old, new in reelsChanged(old: old, new: new) }
    }

    // MARK: Chrome

    private func chrome(viewport: CGSize) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: QSpace.s) {
                todayChip
                Spacer(minLength: QSpace.s)
                MapRoundButton(icon: .chartBar, label: "Progress") { open(.progress, haptic: .navigate) }
                MapRoundButton(icon: .minus, label: "Zoom out") { zoom(by: -1, viewport: viewport) }
                MapRoundButton(icon: .plus, label: "Zoom in") { zoom(by: 1, viewport: viewport) }
                MapRoundButton(icon: .adjustmentsHorizontal, label: "Settings", iconSize: 20) {
                    open(.settings, haptic: .navigate)
                }
            }
            .qAppear(index: 0)
            Spacer()
            QPillButton("Add a reel", icon: .plus, style: .primary, haptic: nil) { open(.capture, haptic: .navigate) }
                .accessibilityHint("Paste a link to a reel you saved")
                .qAppear(index: 1)
        }
        .padding(.horizontal, QSpace.margin)
        .padding(.top, QSpace.s)
        .padding(.bottom, QSpace.m)
    }

    private var todayChip: some View {
        let agenda = app.agenda
        let done = agenda.filter(\.isDone).count
        let title = agenda.isEmpty ? "Today" : "\(done)/\(agenda.count) today"
        return Button {
            open(.today, haptic: .navigate)
        } label: {
            Text(title)
                .qText(.bodyStrong, color: QColor.textPrimary)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(done)))
                .padding(.horizontal, QSpace.m)
                .frame(minHeight: 44)
                .background {
                    Capsule(style: .continuous)
                        .fill(QGradient.card)
                        .shadow(color: Color.black.opacity(0.35), radius: 10, x: 0, y: 5)
                }
                .contentShape(Capsule())
        }
        .buttonStyle(QPressableStyle(haptic: nil, pressedScale: 0.94))
        .animation(QMotion.reduced(QMotion.spring, reduceMotion: reduceMotion), value: done)
        .accessibilityLabel(agenda.isEmpty ? "Today" : "\(done) of \(agenda.count) done today")
        .accessibilityHint("Opens today")
    }

    /// No reel of the person's own yet (the onboarding example does not count).
    private var needsFirstReel: Bool {
        let demo = app.demoReelIds
        return !app.visibleReels.contains { !demo.contains($0.id) }
    }

    // MARK: Map actions

    private func tap(_ node: MindMapLayout.Node) {
        switch node.kind {
        case .start:
            return
        case .empty:
            open(.capture, haptic: .nodePickUp)
        case .reel(let reel, _, _, _):
            open(.reel(reel.id), haptic: .nodePickUp)
        case .step(let step, _, _, _):
            open(.focus(stepId: step.id), haptic: .nodePickUp)
        case .locked(let reel, _):
            askForPlan(reelId: reel.id, tapped: true)
        }
    }

    private func zoom(by direction: CGFloat, viewport: CGSize) {
        QHaptics.shared.play(.select)
        let current = camera ?? MindMapCamera.initial(
            content: MindMapLayout(reels: app.visibleReels, app: app).size, viewport: viewport
        )
        let centre = CGPoint(x: viewport.width / 2, y: viewport.height / 2)
        qWithAnimation(QMotion.spring, reduceMotion: reduceMotion) {
            camera = current.zoomed(to: current.zoom + direction * MindMapCamera.step, around: centre)
        }
    }

    /// A plan is asked for: the quiz when a pass has room, otherwise the paywall.
    private func askForPlan(reelId: UUID, tapped: Bool) {
        guard app.reel(id: reelId) != nil, app.plan(forReel: reelId) == nil else { return }
        if app.canGeneratePlan {
            if tapped { QHaptics.shared.play(.nodePickUp) }
            app.quizReelId = reelId
        } else {
            QHaptics.shared.play(.warning)
            app.paywallContext = .waitingReel(reelId: reelId)
        }
    }

    // MARK: Presenting, one at a time

    private func open(_ next: MapSheet, haptic: QHaptic) {
        QHaptics.shared.play(haptic)
        present(.sheet(next))
    }

    private func present(_ route: MapRoute) {
        guard sheet == nil, cover == nil else {
            queued = route
            sheet = nil
            cover = nil
            return
        }
        apply(route)
    }

    private func apply(_ route: MapRoute) {
        switch route {
        case .sheet(let next):
            presented = next
            sheet = next
        case .quiz(let reelId):
            cover = ReelSelection(id: reelId)
        }
    }

    private var sheetBinding: Binding<MapSheet?> {
        Binding(get: { sheet }, set: { sheet = $0 })
    }

    private var coverBinding: Binding<ReelSelection?> {
        Binding(get: { cover }, set: { selection in
            cover = selection
            if selection == nil { app.quizReelId = nil }
        })
    }

    private func sheetClosed() {
        let closed = presented
        presented = nil
        if closed?.isPaywall == true, app.paywallContext != nil, !(queuedIsPaywall) {
            app.paywallContext = nil
        }
        if presentQueued() { return }
        if let reelId = savedReelId {
            savedReelId = nil
            land(reelId, thenAsk: true)
        } else if let reelId = unlockedReelId {
            unlockedReelId = nil
            // A reel that already has answers gets its plan by itself once plans unlock.
            if app.reel(id: reelId)?.quiz == nil { askForPlan(reelId: reelId, tapped: false) }
        }
    }

    private func coverClosed() {
        if app.quizReelId != nil { app.quizReelId = nil }
        _ = presentQueued()
    }

    private var queuedIsPaywall: Bool {
        if case .sheet(let next) = queued { return next.isPaywall }
        return false
    }

    /// Opens whatever was asked for while something else was open. True when it did.
    private func presentQueued() -> Bool {
        guard let next = queued else { return false }
        queued = nil
        apply(next)
        return true
    }

    // MARK: Reacting to the app

    /// Moments set before the map existed (onboarding's example plan) are not replayed.
    private func clearStaleMoments() {
        app.freshPlanReelId = nil
        app.freshDoneStepId = nil
        if let reelId = app.quizReelId { present(.quiz(reelId)) }
        if let context = app.paywallContext { present(.sheet(.paywall(context))) }
    }

    private func quizChanged(_ reelId: UUID?) {
        if let reelId {
            if cover?.id != reelId { present(.quiz(reelId)) }
        } else if cover != nil {
            cover = nil
        }
    }

    private func paywallChanged(_ context: PaywallContext?) {
        if let context {
            if sheet != .paywall(context) { present(.sheet(.paywall(context))) }
        } else if sheet?.isPaywall == true {
            sheet = nil
        }
    }

    /// A reel that arrived from the share sheet lands at once; a pasted one lands when the
    /// add sheet has closed (see `sheetClosed`).
    private func reelsChanged(old: [UUID], new: [UUID]) {
        let added = new.filter { !old.contains($0) }
        guard let newest = added.last, newest != savedReelId, sheet == nil else { return }
        land(newest, thenAsk: false)
    }

    private func land(_ reelId: UUID, thenAsk: Bool) {
        QHaptics.shared.play(.reelLanded)
        qWithAnimation(QMotion.heavy, reduceMotion: reduceMotion) {
            camera = nil
            landingId = reelId
        }
        Task {
            try? await Task.sleep(nanoseconds: Self.planAskDelay)
            if landingId == reelId { landingId = nil }
            if thenAsk && sheet == nil && cover == nil { askForPlan(reelId: reelId, tapped: false) }
        }
    }

    /// The paywall plays its own success haptic; here the map only remembers the reel.
    private func paywallUnlocked(_ context: PaywallContext) {
        switch context {
        case .allowanceReached(let reelId), .waitingReel(let reelId):
            unlockedReelId = reelId
        case .onboarding, .settings:
            break
        }
        sheet = nil
    }
}
