import Foundation
import QuibleeCore

/// What happened when a plan was asked for.
enum PlanOutcome {
    case written(Plan)
    case locked(PlanLockReason)
    case failed
}

/// Passes and plans.
///
/// The rule (`PlanAllowance`): saving reels is free; a plan needs an active Starter pass with
/// plans left this calendar month (UTC, like the server) or an Unlimited pass. With a server
/// configured, the server alone decides and the phone never writes a plan itself. With no
/// server, the phone applies the same rule before writing one.
extension AppState {
    static let demoURL = "https://quiblee.app/demo"

    // MARK: Reading

    /// The onboarding example reel never counts as a saved reel or against the allowance.
    var demoReelIds: Set<UUID> {
        Set(snapshot.reels.filter { $0.url == Self.demoURL }.map(\.id))
    }

    var planAllowance: PlanAllowance {
        let demo = demoReelIds
        let dates = snapshot.plans.filter { !demo.contains($0.reelId) }.map(\.createdAt)
        return PlanAllowance.evaluate(
            entitlement: snapshot.entitlement, planDates: dates, now: Date(), calendar: PlanAllowance.utcCalendar
        )
    }

    /// Whether a plan may be written now. With a server this is the phone's best guess; the
    /// server still has the final say.
    var canGeneratePlan: Bool { planAllowance.canGenerate }
    /// Plans left this calendar month; nil for Unlimited.
    var plansLeftThisMonth: Int? { planAllowance.remaining }
    var passTier: Entitlement.Tier { snapshot.entitlement.effectiveTier() }
    var hasActivePass: Bool { snapshot.entitlement.isActive() }

    /// Compatibility for screens written for the old "Plus" pass: any active pass.
    var isPlus: Bool { hasActivePass }
    /// Compatibility for screens written for the old free allowance: plans left this month,
    /// 0 when there is no cap (check `hasActivePass` / `plansLeftThisMonth` first).
    var freePlansLeft: Int { plansLeftThisMonth ?? 0 }
    /// Compatibility name for `canGeneratePlan`.
    var canWritePlan: Bool { canGeneratePlan }

    // MARK: Quiz and plan

    /// Stores the quiz answers, then asks for the plan. Returns nil when no plan was written;
    /// when the pass refuses, the reel is kept as waiting with its answers and the paywall opens.
    @discardableResult
    func submitQuiz(reelId: UUID, answers: [String: Int], chosenAreaId: UUID? = nil) async -> Plan? {
        let result = QuizScoring.score(answers)
        let areaId = chosenAreaId
            ?? areas.first { $0.key == result.areaKey }?.id
            ?? areas.first?.id
        update(reelId: reelId) { reel in
            reel.quiz = answers
            reel.importance = result.importance
            reel.intensity = result.intensity
            reel.areaId = areaId
            reel.status = .quizzed
        }
        return await requestPlan(reelId: reelId)
    }

    /// Asks for the plan of a reel whose quiz is answered (also a retry after a failure).
    @discardableResult
    func requestPlan(reelId: UUID) async -> Plan? {
        switch await writePlan(reelId: reelId) {
        case .written(let plan):
            return plan
        case .locked(let reason):
            update(reelId: reelId) { $0.status = .waiting }
            lastPlanLock = reason
            paywallContext = .allowanceReached(reelId: reelId)
            return nil
        case .failed:
            return nil
        }
    }

    func writePlan(reelId: UUID) async -> PlanOutcome {
        guard let reel = self.reel(id: reelId) else { return .failed }
        if let existing = self.plan(forReel: reelId) { return .written(existing) }
        if !usesServer, let reason = planAllowance.lockReason { return .locked(reason) }

        let area = self.area(id: reel.areaId)
        let busy = busyRanges()
        return await whileWritingPlan { () async -> PlanOutcome in
            do {
                let plan = try await backend.generatePlan(for: reel, area: area, quiz: reel.quiz ?? [:], busy: busy)
                return .written(keep(plan, forReel: reelId, busy: busy))
            } catch BackendError.planLocked(let reason) {
                return .locked(reason)
            } catch BackendError.unsupportedLink {
                toast = "Plans are written for Instagram, TikTok and YouTube links."
                return .failed
            } catch {
                toast = usesServer
                    ? "Could not reach Quiblee to write the plan. Your answers are saved. Try again."
                    : "Could not write the plan. Try again."
                return .failed
            }
        }
    }

    private func keep(_ plan: Plan, forReel reelId: UUID, busy: [Range<Int>]) -> Plan {
        var placed = plan
        placed.steps = DayPlanner.place(plan.steps, busy: busy)
        mutate { snapshot in
            snapshot.plans.append(placed)
            snapshot.plansWritten += 1
        }
        update(reelId: reelId) { $0.status = .planned }
        freshPlanReelId = reelId
        return placed
    }

    /// Onboarding's first reel: a bundled example, written on the phone. It is saved like any
    /// other but never counts against the allowance (see `demoReelIds`).
    @discardableResult
    func planDemo(note: String, answers: [String: Int]) async -> Plan? {
        let existing = snapshot.reels.first { $0.url == Self.demoURL && $0.status != .archived }
        let reel = existing ?? addReel(url: Self.demoURL, platform: .other, externalId: nil, note: note)
        let result = QuizScoring.score(answers)
        update(reelId: reel.id) { current in
            current.userNote = note
            current.quiz = QuizScoring.normalized(answers)
            current.importance = result.importance
            current.intensity = result.intensity
            current.areaId = self.areas.first { $0.key == result.areaKey }?.id
            current.status = .quizzed
        }
        guard let fresh = self.reel(id: reel.id) else { return nil }
        let plan: Plan
        do {
            plan = try await fallback.generatePlan(
                for: fresh, area: self.area(id: fresh.areaId), quiz: fresh.quiz ?? [:], busy: []
            )
        } catch {
            toast = "Could not write the example plan."
            return nil
        }
        var placed = plan
        placed.steps = DayPlanner.place(plan.steps, busy: [])
        mutate { snapshot in
            snapshot.plans.removeAll { $0.reelId == reel.id }
            snapshot.plans.append(placed)
        }
        update(reelId: reel.id) { $0.status = .planned }
        freshPlanReelId = reel.id
        return placed
    }

    /// Once plans unlock, waiting reels with answers get their plans, oldest first, until the
    /// pass runs out of room; waiting reels without answers go back to the quiz queue.
    func planWaitingReels() async {
        for reel in waitingReels {
            guard reel.quiz != nil else {
                update(reelId: reel.id) { $0.status = .captured }
                continue
            }
            update(reelId: reel.id) { $0.status = .quizzed }
            switch await writePlan(reelId: reel.id) {
            case .written:
                continue
            case .locked(let reason):
                update(reelId: reel.id) { $0.status = .waiting }
                lastPlanLock = reason
                return
            case .failed:
                update(reelId: reel.id) { $0.status = .waiting }
                return
            }
        }
    }

    private func busyRanges() -> [Range<Int>] {
        agenda.compactMap { item in
            guard let start = item.step.startMinute else { return nil }
            return start..<(start + max(item.step.durationMinutes, 5))
        }
    }

    // MARK: Passes

    /// Stores what the pass is. When this unlocks plans, the paywall closes and waiting reels
    /// are planned. With a server, pass only what the server returned.
    func applyEntitlement(_ entitlement: Entitlement) {
        let couldGenerate = canGeneratePlan
        mutate { $0.entitlement = entitlement }
        guard !couldGenerate, canGeneratePlan else { return }
        paywallContext = nil
        lastPlanLock = nil
        Task { await planWaitingReels() }
    }
}
