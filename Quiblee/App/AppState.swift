import Foundation
import Observation
import WidgetKit
import QuibleeCore

/// Why the paywall is being shown, so it can say the right thing.
/// For `.allowanceReached`, `AppState.lastPlanLock` says whether there is no pass or the
/// month's Starter plans are used.
enum PaywallContext: Identifiable, Equatable {
    case onboarding
    case allowanceReached(reelId: UUID)
    case waitingReel(reelId: UUID)
    case settings

    var id: String {
        switch self {
        case .onboarding: return "onboarding"
        case .allowanceReached(let reelId): return "allowance-\(reelId.uuidString)"
        case .waitingReel(let reelId): return "waiting-\(reelId.uuidString)"
        case .settings: return "settings"
        }
    }
}

/// The single source of truth for the app.
///
/// Views read from it and call its actions. It keeps one `AppSnapshot`, saves it after every
/// change, and talks to the backend. Saving reels and checking steps work offline. Writing a
/// plan needs a pass (`PlanAllowance`): with a server configured only the server may write
/// one; with no server the same rule is applied on the phone.
///
/// Plans and passes live in `AppState+Plans.swift`; steps, progress and onboarding answers in
/// `AppState+Progress.swift`.
@MainActor
@Observable
final class AppState {
    private(set) var snapshot: AppSnapshot

    /// The reel whose quiz should be on screen.
    var quizReelId: UUID?
    /// Set when a plan has just been written; the home screen cheers for it, then clears it.
    var freshPlanReelId: UUID?
    /// Set when a step has just been checked; the home screen reacts, then clears it.
    var freshDoneStepId: UUID?
    var paywallContext: PaywallContext?
    var toast: String?
    /// Why the last plan was refused, for the paywall's words. Cleared when plans unlock.
    var lastPlanLock: PlanLockReason?
    /// True after the server could not be reached to check the pass; the last known pass is
    /// shown meanwhile and the server still decides on every plan.
    private(set) var passCheckFailed = false
    private(set) var isWritingPlan = false

    let calendar: Calendar
    let backend: ReelBackend
    let fallback = LocalBackend()
    private let store: SnapshotStore
    private let inbox: InboxQueue?

    init(
        store: SnapshotStore = .shared(),
        inbox: InboxQueue? = .shared(),
        backend: ReelBackend = LocalBackend(),
        calendar: Calendar = .current
    ) {
        self.store = store
        self.inbox = inbox
        self.backend = backend
        self.calendar = calendar
        do {
            self.snapshot = try store.load()
        } catch {
            self.snapshot = AppSnapshot()
            self.toast = "Your saved reels could not be read. Starting fresh."
        }
    }

    // MARK: Reading

    var today: DayKey { DayKey(date: Date(), calendar: calendar) }
    var areas: [LifeArea] { snapshot.areas.sorted { $0.sort < $1.sort } }
    var onboardingDone: Bool { snapshot.onboardingDone }
    var displayName: String { snapshot.displayName }
    /// True when a server decides on plans; false when everything runs on the phone.
    var usesServer: Bool { !backend.isLocal }

    var visibleReels: [Reel] {
        snapshot.reels.filter { $0.status != .archived }.sorted { $0.createdAt < $1.createdAt }
    }

    var unplannedReels: [Reel] {
        visibleReels.filter { $0.status == .captured || $0.status == .quizzed }
    }

    var waitingReels: [Reel] {
        visibleReels.filter { $0.status == .waiting }
    }

    var agenda: [AgendaItem] {
        snapshot.agenda(on: today, calendar: calendar)
    }

    func reels(in area: LifeArea) -> [Reel] {
        visibleReels.filter { $0.areaId == area.id }
    }

    func reel(id: UUID) -> Reel? { snapshot.reel(id: id) }
    func plan(forReel reelId: UUID) -> Plan? { snapshot.plan(forReel: reelId) }
    func area(id: UUID?) -> LifeArea? { snapshot.area(id: id) }
    func progress(for area: LifeArea) -> Double { snapshot.progress(forArea: area.id) }
    func isDone(_ step: PlanStep) -> Bool { snapshot.isDone(stepId: step.id, on: today) }

    func momentum(for step: PlanStep) -> HabitMomentum {
        StreakEngine.summary(
            done: snapshot.doneDays(forStep: step.id), frequency: step.frequency,
            today: today, calendar: calendar
        )
    }

    func doneDays(for step: PlanStep) -> Set<DayKey> {
        snapshot.doneDays(forStep: step.id)
    }

    // MARK: Lifecycle

    /// Call when the app opens or returns to the foreground.
    func refresh() async {
        mergeFromDisk()
        drainInbox()
        await refreshPassFromServer()
    }

    /// With a server, its record of the pass is the truth. Offline, the last known pass stays
    /// and `passCheckFailed` says so; nothing unlocks, because the server checks every plan.
    func refreshPassFromServer() async {
        guard usesServer else { return }
        do {
            let fresh = try await backend.fetchEntitlement()
            passCheckFailed = false
            if fresh != snapshot.entitlement { applyEntitlement(fresh) }
        } catch {
            passCheckFailed = true
        }
    }

    /// Widgets can check steps off while the app is closed; pick those changes up.
    private func mergeFromDisk() {
        let disk: AppSnapshot
        do {
            disk = try store.load()
        } catch {
            toast = "Could not read changes made from the widget."
            return
        }
        let known = Set(snapshot.logs.map { "\($0.stepId)-\($0.logDate.string)" })
        let added = disk.logs.filter { !known.contains("\($0.stepId)-\($0.logDate.string)") }
        guard !added.isEmpty else { return }
        mutate { $0.logs.append(contentsOf: added) }
    }

    /// Turns every link left by the share sheet into a saved reel.
    func drainInbox() {
        guard let inbox else { return }
        let items: [InboxItem]
        do {
            items = try inbox.pending()
        } catch {
            toast = "Could not pick up the reels you shared."
            return
        }
        guard !items.isEmpty else { return }
        for item in items {
            _ = addReel(
                url: item.url, platform: item.platform, externalId: item.externalId,
                note: item.note, importanceHint: item.importanceHint
            )
            do {
                try inbox.remove(id: item.id)
            } catch {
                toast = "A shared reel was saved but could not be cleared from the queue."
            }
        }
        if quizReelId == nil {
            quizReelId = unplannedReels.last?.id
        }
    }

    // MARK: Capturing

    /// Saves a link the person pasted, with a one-line note, exactly as a shared reel is saved
    /// (same dedupe: a link already saved comes back as it is). Only Instagram, TikTok and
    /// YouTube links are accepted. Without a pass with room the reel is saved as waiting.
    func savePastedLink(_ text: String, note: String) -> Result<Reel, PastedLinkError> {
        switch PastedLink.validate(text) {
        case .failure(let error):
            return .failure(error)
        case .success(let link):
            let reel = addReel(
                url: link.url, platform: link.platform, externalId: link.externalId,
                note: PastedLink.cleanNote(note)
            )
            return .success(reel)
        }
    }

    /// Adds a reel from pasted or typed text and shows why when it cannot. Returns nil when the
    /// text holds no supported link. Opens the quiz only when a plan could follow.
    @discardableResult
    func capture(text: String, note: String? = nil, openQuiz: Bool = true) -> Reel? {
        switch savePastedLink(text, note: note ?? "") {
        case .failure(let error):
            toast = error.message
            return nil
        case .success(let reel):
            if openQuiz && reel.status == .captured { quizReelId = reel.id }
            return reel
        }
    }

    /// `importanceHint` (0-100) comes from the slider in the share sheet and pre-fills the
    /// first quiz question, so the person never answers the same thing twice.
    func addReel(
        url: String, platform: ReelPlatform, externalId: String?, note: String?, importanceHint: Int? = nil
    ) -> Reel {
        if let existing = snapshot.reels.first(where: { $0.url == url && $0.status != .archived }) {
            toast = "Already saved"
            return existing
        }
        let status: ReelStatus = canGeneratePlan ? .captured : .waiting
        var reel = Reel(url: url, platform: platform, externalId: externalId, userNote: note, status: status)
        if let importanceHint {
            let clamped = min(max(importanceHint, 0), 100)
            reel.quiz = ["q_pull": 1 + Int((Double(clamped) / 25).rounded())]
        }
        mutate { $0.reels.append(reel) }
        enrich(reelId: reel.id)
        return reel
    }

    /// Asks the backend for the caption and thumbnail. A failure leaves the reel as it was;
    /// the link itself is already saved, so there is nothing to tell the person.
    private func enrich(reelId: UUID) {
        guard let reel = self.reel(id: reelId) else { return }
        Task {
            let enriched: Reel
            do {
                enriched = try await backend.ingest(reel)
            } catch {
                return
            }
            update(reelId: reelId) { current in
                current.author = enriched.author ?? current.author
                current.caption = enriched.caption ?? current.caption
                current.thumbnailUrl = enriched.thumbnailUrl ?? current.thumbnailUrl
            }
        }
    }

    func setNote(_ note: String, forReel reelId: UUID) {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        update(reelId: reelId) { $0.userNote = trimmed.isEmpty ? nil : trimmed }
    }

    // MARK: Account

    func resetEverything() {
        snapshot = AppSnapshot()
        persist()
    }

    /// Deletes the person's data on the server first, and only then clears this phone.
    /// Returns false, leaving everything in place, when the server did not confirm the
    /// deletion, so the person can try again and is never told data is gone when it is not.
    func eraseEverything() async -> Bool {
        do {
            try await backend.deleteAccount()
        } catch {
            return false
        }
        resetEverything()
        return true
    }

    // MARK: Saving (for AppState's own extensions)

    /// Runs `work` with `isWritingPlan` set, so screens can show that a plan is being written.
    func whileWritingPlan<T>(_ work: () async -> T) async -> T {
        isWritingPlan = true
        defer { isWritingPlan = false }
        return await work()
    }

    /// Changes the snapshot and saves it.
    func mutate(_ change: (inout AppSnapshot) -> Void) {
        change(&snapshot)
        persist()
    }

    func update(reelId: UUID, _ change: (inout Reel) -> Void) {
        guard let index = snapshot.reels.firstIndex(where: { $0.id == reelId }) else { return }
        mutate { change(&$0.reels[index]) }
    }

    func update(stepId: UUID, _ change: (inout PlanStep) -> Void) {
        for planIndex in snapshot.plans.indices {
            guard let stepIndex = snapshot.plans[planIndex].steps.firstIndex(where: { $0.id == stepId }) else {
                continue
            }
            mutate { change(&$0.plans[planIndex].steps[stepIndex]) }
            return
        }
    }

    private func persist() {
        do {
            try store.save(snapshot)
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            toast = "Could not save. Free up some space and try again."
        }
    }
}
