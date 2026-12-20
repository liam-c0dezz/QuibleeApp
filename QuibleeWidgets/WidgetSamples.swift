import Foundation

/// Entries the widgets show before real data is read: in the widget gallery and as the
/// redacted placeholder.
extension QuibleeEntry {
    static func empty(at date: Date) -> QuibleeEntry {
        QuibleeEntry(date: date, steps: [], reels: [], streakDays: 0)
    }

    /// One reel with a five-step plan, two steps done, on a four-day run.
    static var sample: QuibleeEntry {
        let reelId = UUID()
        let titles = [
            ("Lay out your shoes by the door", 2),
            ("Walk to the end of the street", 10),
            ("Stretch calves against a wall", 5),
            ("Walk-run for 15 minutes", 15),
            ("Write down how it felt", 3)
        ]
        let steps = titles.enumerated().map { index, pair in
            WidgetStep(
                id: UUID(), reelId: reelId, title: pair.0, minutes: pair.1,
                startMinute: 7 * 60 + index * 30, sort: index, isDone: index < 2
            )
        }
        let reel = WidgetReel(id: reelId, name: "Start running again", importance: 4)
        return QuibleeEntry(date: Date(), steps: steps, reels: [reel], streakDays: 4)
    }
}
