import Foundation
import Observation
import QuibleeCore

/// The fifteen onboarding screens, in the order the person sees them. After the splash and the
/// welcome they alternate between a "talk" (Quib large in the middle with one line) and a
/// "question" (Quib small in a top corner with the choices under him).
enum OnbScreen: Int, CaseIterable {
    case splash, welcome, hello, questionsIntro, question1, question2, weekly
    case question3, question4, reading, read, demo, area, slot, ready

    /// The first screen with the back arrow and the progress bar.
    static let firstWithHeader = OnbScreen.hello

    var showsHeader: Bool { rawValue >= Self.firstWithHeader.rawValue }

    /// How far through the flow this screen is, from 0 on the welcome to 1 on the last screen.
    var progress: Double {
        let span = Double(Self.ready.rawValue - Self.welcome.rawValue)
        return min(max(Double(rawValue - Self.welcome.rawValue) / span, 0), 1)
    }
}

/// Which way the person last moved, so the next screen slides in from the right side.
enum OnbDirection {
    case forward, backward
}

/// Everything onboarding learns. Lives only for the flow; it is saved to `AppState` at the end.
@MainActor
@Observable
final class OnboardingModel {
    private(set) var screen: OnbScreen = .splash
    private(set) var direction: OnbDirection = .forward

    /// The option tapped for each of the four questions, nil until answered.
    private(set) var picks: [Int?] = Array(repeating: nil, count: OnbQuestion.all.count)
    /// Index into `OnbAreaChoice.all`.
    private(set) var area: Int?
    /// Index into `OnbSlot.all`.
    private(set) var slot: Int?

    /// The move Quib plays in answer to a choice, and a count that goes up each time so the
    /// same move can play twice in a row.
    private(set) var reaction: QMascotMove?
    private(set) var reactionCount = 0

    // MARK: Reading

    func pick(forQuestion index: Int) -> Int? {
        picks.indices.contains(index) ? picks[index] : nil
    }

    /// The four answers, once all of them are given.
    var answers: MotivationAnswers? {
        guard picks.count == 4, let q1 = picks[0], let q2 = picks[1], let q3 = picks[2], let q4 = picks[3] else {
            return nil
        }
        return MotivationAnswers(q1: q1, q2: q2, q3: q3, q4: q4)
    }

    /// The motivation read. Questions not answered yet count as their first option, the way the
    /// preview does, so the weekly number can show after the first two questions.
    var read: MotivationRead {
        if let answers { return answers.read }
        let filled = picks.map { $0 ?? 0 }
        return MotivationAnswers(q1: filled[0], q2: filled[1], q3: filled[2], q4: filled[3]).read
    }

    // MARK: Moving

    func next() {
        guard let following = OnbScreen(rawValue: screen.rawValue + 1) else { return }
        direction = .forward
        screen = following
    }

    /// One screen back. "Reading your answers" is skipped on the way back.
    func back() {
        guard screen.rawValue > OnbScreen.welcome.rawValue,
              var previous = OnbScreen(rawValue: screen.rawValue - 1) else { return }
        if previous == .reading { previous = .question4 }
        direction = .backward
        screen = previous
    }

    /// Leaves the splash for the welcome screen. Does nothing once the person has moved on,
    /// so the splash timer and a tap cannot both advance.
    func leaveSplash() {
        guard screen == .splash else { return }
        next()
    }

    /// Leaves "Reading your answers" for the read. Returns false when the person already left.
    func finishReading() -> Bool {
        guard screen == .reading else { return false }
        next()
        return true
    }

    // MARK: Choices

    func answer(question index: Int, option: Int) {
        guard picks.indices.contains(index) else { return }
        picks[index] = option
        react(.hop)
    }

    func chooseArea(_ index: Int) {
        guard OnbAreaChoice.all.indices.contains(index) else { return }
        area = index
        react(.hop)
    }

    func chooseSlot(_ index: Int) {
        guard OnbSlot.all.indices.contains(index) else { return }
        slot = index
        react(.nod)
    }

    private func react(_ move: QMascotMove) {
        reaction = move
        reactionCount += 1
    }
}
