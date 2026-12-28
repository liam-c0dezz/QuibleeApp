import Foundation
import Observation
import QuibleeCore

/// The ten onboarding slides, in the order the person sees them: the intro, the welcome, four
/// questions, the forecast, how rain works, the reminder time and "Send your first reel".
enum OnbScreen: Int, CaseIterable {
    case splash, welcome, question1, question2, question3, question4
    case forecast, howRainWorks, slot, ready

    /// The first slide with the back arrow and the progress bar.
    static let firstWithHeader = OnbScreen.question1

    var showsHeader: Bool { rawValue >= Self.firstWithHeader.rawValue }

    /// How far through the flow this slide is, from 0 on the intro to 1 on the last slide.
    var progress: Double {
        min(max(Double(rawValue) / Double(Self.ready.rawValue), 0), 1)
    }

    /// The sky this slide sits on.
    var sky: QSky {
        switch self {
        case .splash: return .fog
        case .welcome: return .dawn
        case .question1: return .overcast
        case .question2: return .rain
        case .question3: return .fog
        case .question4: return .snow
        case .forecast: return .storm
        case .howRainWorks: return .clear
        case .slot: return .dusk
        case .ready: return .night
        }
    }
}

/// Which way the person last moved, so the next slide comes in from the right side.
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
    /// Index into `OnbSlot.all`.
    private(set) var slot: Int?

    /// True while the intro still hides Quib behind the glass.
    private(set) var isQuibVeiled = true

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

    /// The motivation read. Questions not answered yet count as their first option.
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

    /// One slide back. The welcome is as far back as it goes.
    func back() {
        guard screen.rawValue > OnbScreen.welcome.rawValue,
              let previous = OnbScreen(rawValue: screen.rawValue - 1) else { return }
        direction = .backward
        screen = previous
    }

    /// Lets Quib show through. Called by the intro when the glass has started to open.
    func unveilQuib() {
        isQuibVeiled = false
    }

    /// Leaves the intro for the welcome slide. Does nothing once the person has moved on,
    /// so the intro timer and a tap cannot both advance.
    func leaveSplash() {
        guard screen == .splash else { return }
        unveilQuib()
        next()
    }

    // MARK: Choices

    func answer(question index: Int, option: Int) {
        guard picks.indices.contains(index) else { return }
        picks[index] = option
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
