import AppIntents
import SwiftUI
import WidgetKit
import QuibleeCore

/// One of today's steps, as a widget draws it.
struct WidgetStep: Identifiable, Hashable {
    let id: UUID
    let reelId: UUID
    let title: String
    let minutes: Int
    let startMinute: Int?
    let sort: Int
    let isDone: Bool
}

/// A reel that has steps today: one node at the start of its chain.
struct WidgetReel: Identifiable, Hashable {
    let id: UUID
    let name: String
    /// The person's quiz answer for how much it matters, 0 when unknown.
    let importance: Int
}

/// What a widget shows at one moment. Built from the app's snapshot file, or from samples.
struct QuibleeEntry: TimelineEntry {
    let date: Date
    /// Today's steps across every plan, in agenda order (earliest first).
    let steps: [WidgetStep]
    /// Reels with steps today, most important first.
    let reels: [WidgetReel]
    /// The longest run of days in a row among today's habits.
    let streakDays: Int

    var done: Int { steps.filter(\.isDone).count }
    var planned: Int { steps.count }
    var progress: Double { planned == 0 ? 0 : Double(done) / Double(planned) }
    var isEmpty: Bool { steps.isEmpty }
    var isAllDone: Bool { !steps.isEmpty && steps.allSatisfy(\.isDone) }

    /// The first step not yet done.
    var next: WidgetStep? { steps.first { !$0.isDone } }

    /// The step most recently finished in agenda order, shown when the whole day is done.
    var lastDone: WidgetStep? { steps.last(where: \.isDone) }

    func reel(for step: WidgetStep) -> WidgetReel? {
        reels.first { $0.id == step.reelId }
    }

    /// The most important reel that still has an open step today; if all are done, the
    /// most important reel.
    var focusReel: WidgetReel? {
        reels.first { reel in steps.contains { $0.reelId == reel.id && !$0.isDone } } ?? reels.first
    }

    /// Up to `limit` of the focus reel's steps, in plan order, chosen so the current step
    /// is shown with at most one finished step before it.
    func chainSteps(limit: Int) -> [WidgetStep] {
        guard let focusReel else { return [] }
        let own = steps.filter { $0.reelId == focusReel.id }.sorted { $0.sort < $1.sort }
        guard own.count > limit else { return own }
        let current = own.firstIndex { !$0.isDone } ?? own.count - 1
        let start = max(0, min(current - 1, own.count - limit))
        return Array(own[start..<(start + limit)])
    }
}

extension QuibleeEntry {
    /// Builds an entry from the saved snapshot for the day containing `date`.
    init(snapshot: AppSnapshot, date: Date) {
        let day = DayKey(date: date)
        let items = snapshot.agenda(on: day)
        let steps = items.map { item in
            WidgetStep(
                id: item.step.id, reelId: item.reelId, title: item.step.title,
                minutes: item.step.durationMinutes, startMinute: item.step.startMinute,
                sort: item.step.sort, isDone: item.isDone
            )
        }
        var seen = Set<UUID>()
        let reels = items.compactMap { item -> WidgetReel? in
            guard seen.insert(item.reelId).inserted else { return nil }
            let reel = snapshot.reel(id: item.reelId)
            let name = reel.map(\.subject) ?? item.planTitle
            return WidgetReel(id: item.reelId, name: name, importance: reel?.importance ?? 0)
        }
        // A stable sort keeps agenda order between reels that matter equally.
        let ranked = reels.enumerated()
            .sorted { ($1.element.importance, $0.offset) < ($0.element.importance, $1.offset) }
            .map(\.element)
        self.init(date: date, steps: steps, reels: ranked, streakDays: snapshot.totals(on: day).bestRun)
    }
}

/// Builds the widget timeline from the snapshot file the app saves in the App Group.
///
/// In plain logic: read the file, list today's steps, and ask to be refreshed at each step's
/// start time and again just after midnight. The app also reloads widgets whenever it saves,
/// and WidgetKit reloads them after `ToggleStepIntent` runs.
struct QuibleeTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> QuibleeEntry {
        .sample
    }

    func getSnapshot(in context: Context, completion: @escaping (QuibleeEntry) -> Void) {
        let live = entry(at: Date())
        completion(context.isPreview && live.isEmpty ? .sample : live)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<QuibleeEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let first = entry(at: now)

        let startOfDay = calendar.startOfDay(for: now)
        let stepDates = first.steps
            .compactMap(\.startMinute)
            .compactMap { calendar.date(byAdding: .minute, value: $0, to: startOfDay) }
            .filter { $0 > now }
        let midnight = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? now.addingTimeInterval(86_400)

        let dates = Array(Set(stepDates)).sorted().prefix(12)
        let entries = [first] + dates.map { entry(at: $0) }
        completion(Timeline(entries: entries, policy: .after(midnight.addingTimeInterval(60))))
    }

    /// An unreadable file shows the empty state rather than stale or made-up steps.
    private func entry(at date: Date) -> QuibleeEntry {
        guard let snapshot = try? SnapshotStore.shared().load() else { return .empty(at: date) }
        return QuibleeEntry(snapshot: snapshot, date: date)
    }
}

/// Checks a step off (or back on) straight from the widget, without opening the app.
struct ToggleStepIntent: AppIntent {
    static var title: LocalizedStringResource = "Check off a step"
    static var description = IntentDescription("Marks one of today's steps as done.")

    @Parameter(title: "Step")
    var stepId: String

    init() {}

    init(stepId: UUID) {
        self.stepId = stepId.uuidString
    }

    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: stepId) else { return .result() }
        let store = SnapshotStore.shared()
        var snapshot = try store.load()
        snapshot.toggle(stepId: id, on: .today())
        try store.save(snapshot)
        return .result()
    }
}
