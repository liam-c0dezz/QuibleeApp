import Foundation
import QuibleeCore

/// Steps, the week's progress, and what onboarding learned.
extension AppState {
    // MARK: Steps

    /// Checks or un-checks a step for today. Returns true when it is now done.
    @discardableResult
    func toggle(_ step: PlanStep) -> Bool {
        let day = today
        var nowDone = false
        mutate { nowDone = $0.toggle(stepId: step.id, on: day) }
        if nowDone { freshDoneStepId = step.id }

        let log = snapshot.logs.first { $0.stepId == step.id && $0.logDate == day }
            ?? HabitLog(stepId: step.id, logDate: day)
        Task {
            do {
                try await backend.setLog(log, done: nowDone)
            } catch {
                // The check is saved on the phone either way; only the server copy is behind.
                toast = "Saved on this phone. It will sync later."
            }
        }
        return nowDone
    }

    /// Marks a step done for today. Never un-checks it. Returns true when this call checked it
    /// off, false when it was already done.
    @discardableResult
    func completeStep(_ step: PlanStep) -> Bool {
        guard !isDone(step) else { return false }
        return toggle(step)
    }

    /// Swaps a step for its one- or two-minute version (same step, smaller). Returns the new step.
    @discardableResult
    func shrinkStep(_ step: PlanStep) -> PlanStep {
        let smaller = step.smallerVersion()
        update(stepId: step.id) { $0 = smaller }
        return smaller
    }

    /// Takes a step off today's list; it comes back tomorrow.
    func postponeStepToTomorrow(_ step: PlanStep) {
        let day = today
        let calendar = self.calendar
        update(stepId: step.id) { $0 = $0.postponed(from: day, calendar: calendar) }
    }

    func setHabit(stepId: UUID, isHabit: Bool, frequency: HabitFrequency) {
        update(stepId: stepId) { step in
            step.isHabit = isHabit
            step.frequency = frequency
        }
    }

    func move(stepId: UUID, toMinute minute: Int) {
        let snapped = DayPlanner.roundToGrid(minute)
        update(stepId: stepId) { $0.startMinute = min(max(snapped, 0), DayPlanner.lastStartMinute) }
    }

    func move(reelId: UUID, toArea areaId: UUID) {
        update(reelId: reelId) { $0.areaId = areaId }
    }

    func archive(reelId: UUID) {
        update(reelId: reelId) { $0.status = .archived }
    }

    // MARK: Progress

    /// The last seven days: days showed up, steps and minutes done, reels acted on out of reels
    /// saved, and the current streak. The onboarding example reel is left out.
    var weekProgress: WeekProgress {
        snapshot.weekProgress(today: today, calendar: calendar, excludingReelIds: demoReelIds)
    }

    // MARK: Onboarding

    var motivationAnswers: MotivationAnswers? { snapshot.onboardingAnswers }
    /// The estimate drawn from the onboarding answers, or nil before they were given.
    var motivationRead: MotivationRead? { snapshot.onboardingAnswers?.read }
    var startingArea: LifeArea? { snapshot.area(id: snapshot.startingAreaId) }
    var preferredAnchor: DayAnchor? { snapshot.preferredAnchor }

    func saveOnboardingAnswers(_ answers: MotivationAnswers) {
        mutate { $0.onboardingAnswers = answers }
    }

    func setStartingArea(_ areaId: UUID?) {
        mutate { $0.startingAreaId = areaId }
    }

    func setPreferredAnchor(_ anchor: DayAnchor?) {
        mutate { $0.preferredAnchor = anchor }
    }

    func completeOnboarding(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        mutate { snapshot in
            snapshot.displayName = trimmed
            snapshot.onboardingDone = true
        }
    }
}
