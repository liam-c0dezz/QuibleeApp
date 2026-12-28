import Foundation
import QuibleeCore

/// One choice on a slide: its name and an optional smaller line under it.
struct OnbOption {
    let title: String
    let detail: String
}

/// One of the four onboarding questions with its picture and Quib's pose. The option names
/// and their order come from `MotivationAnswers.questions`, so a pick's index means the same
/// thing here as in the saved answers.
struct OnbQuestion {
    let title: String
    let options: [OnbOption]
    let art: QArt
    let pose: QMascotPose
    /// Short options sit two to a row.
    let isGrid: Bool

    private struct Look {
        let title: String
        let details: [String]
        let art: QArt
        let pose: QMascotPose
        var isGrid = false
    }

    private static let looks: [Look] = [
        Look(
            title: "Do you send yourself motivational reels?",
            details: ["It is basically a hobby", "When one really lands", "Once in a while"],
            art: .send, pose: .think
        ),
        Look(title: "How many on a normal day?", details: [], art: .umbrella, pose: .point, isGrid: true),
        Look(
            title: "How often do you act on one?",
            details: ["They pile up", "When I have energy", "I follow through"],
            art: .hourglass, pose: .sleepy
        ),
        Look(
            title: "Do you know the next step after you save?",
            details: ["I just do not start", "I know what, not when", "I save it and scroll on"],
            art: .compass, pose: .think
        )
    ]

    static let all: [OnbQuestion] = zip(MotivationAnswers.questions, looks).map { question, look in
        let options = question.options.enumerated().map { index, title in
            OnbOption(title: title, detail: look.details.indices.contains(index) ? look.details[index] : "")
        }
        return OnbQuestion(title: look.title, options: options, art: look.art, pose: look.pose, isGrid: look.isGrid)
    }
}

/// One line of the forecast: a picture, a reading and what it means.
struct OnbReading {
    let art: QArt
    let title: String
    let detail: String
}

/// The storm-sky read of the four answers, in weather words. Questions not answered yet
/// count as their first option.
struct OnbForecast {
    let line: String
    let readings: [OnbReading]

    private static let pressure = ["high", "medium", "low"]
    private static let rainfall = ["almost none", "now and then", "steady"]
    private static let visibility = ["clear", "hazy", "poor"]
    private static let visibilityDetail = [
        "You know the step, starting is the hard part", "You know what, not when",
        "You rarely know the next step"
    ]

    init(picks: [Int?]) {
        let sends = Self.clamped(picks, 0), acts = Self.clamped(picks, 2), knows = Self.clamped(picks, 3)
        line = Self.headline(sends: sends, acts: acts)
        readings = [
            OnbReading(
                art: .send, title: "Pressure: \(Self.pressure[sends])",
                detail: "How often something makes you hit save"
            ),
            OnbReading(
                art: .umbrella, title: "Rainfall: \(Self.rainfall[acts])",
                detail: "How often a saved reel turns into doing"
            ),
            OnbReading(
                art: .compass, title: "Visibility: \(Self.visibility[knows])",
                detail: Self.visibilityDetail[knows]
            )
        ]
    }

    private static func headline(sends: Int, acts: Int) -> String {
        if sends == 2 { return "Light cloud. Each one can count." }
        switch acts {
        case 0: return "Heavy cloud, almost no rain."
        case 1: return "Plenty of cloud, patchy rain."
        default: return "Good rain already. Let us steady it."
        }
    }

    /// The pick for a question, held inside 0...2.
    private static func clamped(_ picks: [Int?], _ index: Int) -> Int {
        let pick = picks.indices.contains(index) ? (picks[index] ?? 0) : 0
        return min(max(pick, 0), 2)
    }
}

/// One of the three times of day for the one daily nudge.
struct OnbSlot {
    let title: String
    let anchor: DayAnchor

    private static let minutesPerHour = 60

    /// The clock time the nudge arrives: the start of the anchor's window.
    var detail: String {
        let minute = anchor.window.lowerBound
        return String(format: "%d:%02d", minute / Self.minutesPerHour, minute % Self.minutesPerHour)
    }

    static let all: [OnbSlot] = [
        OnbSlot(title: "Morning", anchor: .morning),
        OnbSlot(title: "Midday", anchor: .midday),
        OnbSlot(title: "Evening", anchor: .evening)
    ]
}
