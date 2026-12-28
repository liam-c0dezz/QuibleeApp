import SwiftUI
import QuibleeCore

/// Quib's short visits to the home header.
///
/// In plain logic:
/// - A visit starts after a reel is saved, a plan is made or a step is finished.
/// - He is shown for about four seconds, then fades out. A newer visit replaces an older one.
/// - A sheet or the quiz would hide him, so a visit asked for while one is open (or cut short
///   by one opening) waits and plays once everything has closed.
extension HomeScreen {
    func greet(_ pose: QMascotPose) {
        guard sheet == nil, cover == nil else {
            waitingVisit = pose
            return
        }
        visitRun += 1
        let run = visitRun
        qWithAnimation(QMotion.spring, reduceMotion: reduceMotion) { visit = pose }
        Task {
            try? await Task.sleep(nanoseconds: Self.visitTime)
            guard run == visitRun else { return }
            qWithAnimation(.easeOut(duration: 0.6), reduceMotion: reduceMotion) { visit = nil }
        }
    }

    /// Something is about to cover the header: a visit in progress is kept for later.
    func holdVisit() {
        guard let pose = visit else { return }
        visitRun += 1
        visit = nil
        waitingVisit = pose
    }

    /// Everything has closed: the visit that was waiting plays now.
    func showWaitingVisit() {
        guard let pose = waitingVisit, sheet == nil, cover == nil else { return }
        waitingVisit = nil
        greet(pose)
    }

    func planMade(_ reelId: UUID?) {
        guard reelId != nil else { return }
        app.freshPlanReelId = nil
        greet(.cheer)
    }

    /// Proud after a step; cheering when that step cleared the whole day.
    func stepFinished(_ stepId: UUID?) {
        guard stepId != nil else { return }
        app.freshDoneStepId = nil
        let agenda = app.agenda
        greet(!agenda.isEmpty && agenda.allSatisfy(\.isDone) ? .cheer : .proud)
    }
}
