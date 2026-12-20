import Foundation
import QuibleeCore

/// One of the four onboarding questions, with what Quib says and how he stands for each answer.
/// The wording comes from `MotivationAnswers.questions`.
struct OnbQuestion {
    let prompt: String
    let options: [String]
    let says: [String]
    let poses: [QMascotPose]

    private static let reactions: [(says: [String], poses: [QMascotPose])] = [
        (["Same. My saved folder is huge.", "Now and then. Got it.", "Honest! I like that."],
         [.cheer, .idle, .shy]),
        (["A careful saver.", "A steady stream.", "That is a lot of intentions.", "Wow. A firehose."],
         [.idle, .proud, .think, .cheer]),
        (["That is the gap I close.", "Some stick. Most do not?", "Impressive. Truly."],
         [.shy, .think, .proud]),
        (["Then you only need the nudge.", "Roughly is where plans stall.", "That is exactly my job."],
         [.proud, .think, .point])
    ]

    static let all: [OnbQuestion] = zip(MotivationAnswers.questions, reactions).map { question, reaction in
        OnbQuestion(prompt: question.prompt, options: question.options, says: reaction.says, poses: reaction.poses)
    }

    /// Quib's line: the question itself until it is answered, then his reaction.
    func line(for pick: Int?) -> String {
        guard let pick, says.indices.contains(pick) else { return prompt }
        return says[pick]
    }

    func pose(for pick: Int?) -> QMascotPose {
        guard let pick, poses.indices.contains(pick) else { return .think }
        return poses[pick]
    }
}

/// The name and pose shown on the motivation read for each kind of saver.
extension MotivationKind {
    var typeName: String {
        switch self {
        case .collector: return "The Collector"
        case .sometimesDoer: return "The Sometimes-Doer"
        case .finisher: return "The Finisher"
        }
    }

    var quibPose: QMascotPose {
        switch self {
        case .collector: return .point
        case .sometimesDoer: return .proud
        case .finisher: return .shy
        }
    }
}

/// One of the six starting areas. `key` matches `LifeArea.key`.
struct OnbAreaChoice {
    let key: String
    let title: String
    let detail: String

    static let all: [OnbAreaChoice] = [
        OnbAreaChoice(key: "body", title: "Body", detail: "stretches, runs, food"),
        OnbAreaChoice(key: "mind", title: "Mind", detail: "books, focus, calm"),
        OnbAreaChoice(key: "craft", title: "Craft", detail: "drawing, music, code"),
        OnbAreaChoice(key: "home", title: "Home", detail: "cooking, cleaning"),
        OnbAreaChoice(key: "people", title: "People", detail: "friends, family"),
        OnbAreaChoice(key: "play", title: "Play", detail: "trips, games, fun")
    ]
}

/// One of the four "when do you have a few minutes" choices.
struct OnbSlot {
    let title: String
    let detail: String
    let anchor: DayAnchor

    static let all: [OnbSlot] = [
        OnbSlot(title: "Morning", detail: "6 to 11", anchor: .morning),
        OnbSlot(title: "Afternoon", detail: "12 to 5", anchor: .afternoon),
        OnbSlot(title: "Evening", detail: "6 to 10", anchor: .evening),
        OnbSlot(title: "Any time", detail: "wherever it fits", anchor: .anytime)
    ]
}
