import Foundation

/// Writes a plan on the device, with no network and no AI.
///
/// The app uses it when Supabase is not configured, when the phone is offline, or when the
/// server call fails. In plain logic: the more the reel matters (light, steady, full), the
/// more steps it gets; the life area decides the time of day; the middle steps repeat as habits.
public enum LocalPlanGenerator {
    struct Template {
        let title: String
        let detail: String
        let minutes: Int
        let isHabit: Bool
        let frequency: HabitFrequency
        let usesAreaAnchor: Bool
    }

    public static func stepCount(for intensity: PlanIntensity) -> Int {
        switch intensity {
        case .light: return 2
        case .steady: return 3
        case .full: return 5
        }
    }

    public static func anchor(forAreaKey key: String) -> DayAnchor {
        switch key {
        case "body": return .morning
        case "mind": return .evening
        case "craft": return .midday
        case "home": return .evening
        case "people": return .afternoon
        case "play": return .afternoon
        default: return .anytime
        }
    }

    public static func makePlan(
        for reel: Reel, area: LifeArea?, intensity: PlanIntensity, busy: [Range<Int>] = [],
        anchor: DayAnchor? = nil, minutesCap: Int? = nil, now: Date = Date()
    ) -> Plan {
        let planId = UUID()
        let subject = reel.subject
        let areaAnchor = anchor ?? self.anchor(forAreaKey: area?.key ?? "")
        let chosen = templates(subject: subject).prefix(stepCount(for: intensity))

        let steps = chosen.enumerated().map { index, template in
            PlanStep(
                planId: planId,
                sort: index,
                title: template.title,
                detail: template.detail,
                anchor: template.usesAreaAnchor ? areaAnchor : .anytime,
                durationMinutes: max(2, min(template.minutes, minutesCap ?? template.minutes)),
                isHabit: template.isHabit,
                frequency: template.frequency
            )
        }

        return Plan(
            id: planId,
            reelId: reel.id,
            title: title(subject: subject),
            summary: summary(area: area, intensity: intensity),
            createdAt: now,
            steps: DayPlanner.place(steps, busy: busy)
        )
    }

    static func title(subject: String) -> String {
        let trimmed = subject.trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        return trimmed == "this idea" ? "Make this one real" : trimmed
    }

    static func summary(area: LifeArea?, intensity: PlanIntensity) -> String {
        let place = area.map { "your \($0.title) area" } ?? "your day"
        switch intensity {
        case .light: return "A small first try for \(place)."
        case .steady: return "A first try, then a repeat you can keep, for \(place)."
        case .full: return "A full routine built up over the week for \(place)."
        }
    }

    static func templates(subject: String) -> [Template] {
        [
            Template(
                title: "Name the one thing to copy",
                detail: "Watch it once more and write down the single move worth keeping from: \(subject)",
                minutes: 5, isHabit: false, frequency: .daily, usesAreaAnchor: false
            ),
            Template(
                title: "Do the smallest version",
                detail: "Ten minutes, no setup beyond what is already in reach. Done counts more than good.",
                minutes: 10, isHabit: true, frequency: .daily, usesAreaAnchor: true
            ),
            Template(
                title: "Set up what it needs",
                detail: "Lay out, buy or book whatever stopped you from starting straight away.",
                minutes: 15, isHabit: false, frequency: .daily, usesAreaAnchor: false
            ),
            Template(
                title: "Go one size bigger",
                detail: "Same thing, a little longer or a little harder than last time.",
                minutes: 25, isHabit: true, frequency: .timesPerWeek(3), usesAreaAnchor: true
            ),
            Template(
                title: "Look back and adjust",
                detail: "What worked, what did not, and what changes next week.",
                minutes: 10, isHabit: true, frequency: .weekdays([7]), usesAreaAnchor: false
            )
        ]
    }
}
