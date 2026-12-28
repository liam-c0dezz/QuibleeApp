import SwiftUI
import QuibleeCore

/// The home of the app: a sky map of the reels you saved and the plans they became.
///
/// In plain logic:
/// - The map: each saved reel is a cloud. A reel with a plan has its steps hanging below it as
///   drops; a reel with no plan is a dimmed holding cloud with "Make it rain" under it.
/// - The sky behind follows the day (see `HomeWeather`): rain while drops are due, clear once
///   they are done or when nothing is saved, overcast when clouds are only holding.
/// - Top: sky cover (opens Drift, today's drops), zoom out, zoom in, Settings; under it the
///   headline. Bottom: the dock with Drift, Climate and "add a reel".
/// - Quib is not on this screen, except for a short visit: he drops into his own slot beside
///   the headline for about four seconds after a reel is saved, a plan is made or a step is
///   finished, then fades out. A visit waits until no sheet is open.
/// - With no reels yet, the "Send your first reel" pop-up covers the map and cannot be closed.
/// - Every sheet opens from here, one at a time (see `MapSheet`); the quiz is a full-screen
///   cover (the quiz opens the plan-ready sheet itself once a plan is written).
@MainActor
struct HomeScreen: View {
    @Environment(AppState.self) var app
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    @State var sheet: MapSheet?
    @State var cover: ReelSelection?
    @State private var queued: MapRoute?
    @State private var presented: MapSheet?
    @State private var camera: MindMapCamera?
    @State private var landingId: UUID?
    @State private var savedReelId: UUID?
    @State private var unlockedReelId: UUID?
    // The visit state is used by the extension in HomeVisits.swift, so it is not private.
    @State var visit: QMascotPose?
    @State var waitingVisit: QMascotPose?
    @State var visitRun = 0

    private static let fitInsets = EdgeInsets(
        top: MindMapCamera.initialTop, leading: 20, bottom: 120, trailing: 20
    )
    private static let planAskDelay: UInt64 = 900_000_000
    static let visitTime: UInt64 = 4_000_000_000

    init() {}

    var body: some View {
        let weather = HomeWeather(app: app)
        return GeometryReader { proxy in
            ZStack {
                MindMapCanvas(
                    layout: MindMapLayout(reels: app.visibleReels, app: app),
                    sky: weather.sky,
                    camera: $camera,
                    landingId: landingId,
                    areaTitle: { reel in app.area(id: reel.areaId)?.title },
                    fitInsets: Self.fitInsets,
                    onTap: tap
                )
                .ignoresSafeArea()
                chrome(viewport: proxy.size, weather: weather)
                    .environment(\.qSky, weather.sky)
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
        .onChange(of: app.freshPlanReelId) { _, reelId in planMade(reelId) }
        .onChange(of: app.freshDoneStepId) { _, stepId in stepFinished(stepId) }
    }

    // MARK: Chrome

    private func chrome(viewport: CGSize, weather: HomeWeather) -> some View {
        VStack(spacing: QSpace.m) {
            HStack(spacing: QSpace.s) {
                SkyCoverChip(cover: weather.cover) { open(.today, haptic: .navigate) }
                Spacer(minLength: QSpace.s)
                MapRoundButton(icon: .minus, label: "Zoom out") { zoom(by: -1, viewport: viewport) }
                MapRoundButton(icon: .plus, label: "Zoom in") { zoom(by: 1, viewport: viewport) }
                MapRoundButton(icon: .adjustmentsHorizontal, label: "Settings", iconSize: 20) {
                    open(.settings, haptic: .navigate)
                }
            }
            .qAppear(index: 0)
            HomeHeadline(text: weather.headline, visit: visit)
                .qAppear(index: 1)
            Spacer()
            HomeDock(
                onDrift: { open(.today, haptic: .navigate) },
                onClimate: { open(.progress, haptic: .navigate) },
                onAdd: { open(.capture, haptic: .navigate) }
            )
            .qAppear(index: 2)
        }
        .padding(.horizontal, QSpace.margin)
        .padding(.top, QSpace.s)
        .padding(.bottom, QSpace.m)
    }

    /// No reel of the person's own yet (the onboarding example does not count).
    private var needsFirstReel: Bool {
        let demo = app.demoReelIds
        return !app.visibleReels.contains { !demo.contains($0.id) }
    }

    // MARK: Map actions

    private func tap(_ node: MindMapLayout.Node) {
        switch node.kind {
        case .empty:
            open(.capture, haptic: .nodePickUp)
        case .reel(let reel, _, _, _):
            open(.reel(reel.id), haptic: .nodePickUp)
        case .step(let step, _, _, _, _):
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
        holdVisit()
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
        showWaitingVisit()
    }

    private func coverClosed() {
        if app.quizReelId != nil { app.quizReelId = nil }
        if presentQueued() { return }
        showWaitingVisit()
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
        greet(.wave)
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
