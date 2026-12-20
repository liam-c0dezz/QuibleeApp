import Foundation

/// Everything the app knows, in one value that is saved as one JSON file.
///
/// The file sits in the App Group container so the app, the share extension and the widgets
/// all read the same truth.
public struct AppSnapshot: Codable, Equatable, Sendable {
    public var areas: [LifeArea]
    public var reels: [Reel]
    public var plans: [Plan]
    public var logs: [HabitLog]
    public var entitlement: Entitlement
    public var onboardingDone: Bool
    public var displayName: String
    /// Plans written so far, ever. Kept for older snapshots and as a statistic; the monthly
    /// allowance is counted from `plans` (see `PlanAllowance`).
    public var plansWritten: Int
    /// The four onboarding answers behind the motivation read. Nil until onboarding asks them.
    public var onboardingAnswers: MotivationAnswers?
    /// The life area the person chose to start with.
    public var startingAreaId: UUID?
    /// When the person's day has room, as chosen in onboarding.
    public var preferredAnchor: DayAnchor?

    public init(
        areas: [LifeArea] = LifeArea.makeDefaults(), reels: [Reel] = [], plans: [Plan] = [],
        logs: [HabitLog] = [], entitlement: Entitlement = .free, onboardingDone: Bool = false,
        displayName: String = "", plansWritten: Int = 0, onboardingAnswers: MotivationAnswers? = nil,
        startingAreaId: UUID? = nil, preferredAnchor: DayAnchor? = nil
    ) {
        self.areas = areas
        self.reels = reels
        self.plans = plans
        self.logs = logs
        self.entitlement = entitlement
        self.onboardingDone = onboardingDone
        self.displayName = displayName
        self.plansWritten = plansWritten
        self.onboardingAnswers = onboardingAnswers
        self.startingAreaId = startingAreaId
        self.preferredAnchor = preferredAnchor
    }

    /// New fields are optional, so snapshots saved by older versions still decode.
    enum CodingKeys: String, CodingKey {
        case areas, reels, plans, logs, entitlement
        case onboardingDone = "onboarding_done"
        case displayName = "display_name"
        case plansWritten = "plans_written"
        case onboardingAnswers = "onboarding_answers"
        case startingAreaId = "starting_area_id"
        case preferredAnchor = "preferred_anchor"
    }
}

/// One line of today's agenda, ready to draw.
public struct AgendaItem: Identifiable, Equatable, Sendable {
    public let step: PlanStep
    public let planTitle: String
    public let reelId: UUID
    public let colorIndex: Int
    public let isDone: Bool
    public let momentum: HabitMomentum

    public var id: UUID { step.id }
}

public extension AppSnapshot {
    func plan(forReel reelId: UUID) -> Plan? {
        plans.first { $0.reelId == reelId }
    }

    func area(id: UUID?) -> LifeArea? {
        guard let id else { return nil }
        return areas.first { $0.id == id }
    }

    func reel(id: UUID) -> Reel? {
        reels.first { $0.id == id }
    }

    func doneDays(forStep stepId: UUID) -> Set<DayKey> {
        Set(logs.filter { $0.stepId == stepId }.map(\.logDate))
    }

    func isDone(stepId: UUID, on day: DayKey) -> Bool {
        logs.contains { $0.stepId == stepId && $0.logDate == day }
    }

    /// Today's steps across every active plan, earliest first.
    func agenda(on day: DayKey, calendar: Calendar = .current) -> [AgendaItem] {
        let activeReels = Dictionary(
            reels.filter { $0.status == .planned }.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var items: [AgendaItem] = []

        for plan in plans {
            guard let reel = activeReels[plan.reelId] else { continue }
            let colorIndex = area(id: reel.areaId)?.colorIndex ?? 0
            for step in DayPlanner.agenda(steps: plan.steps, on: day, calendar: calendar) {
                let done = doneDays(forStep: step.id)
                // A one-off step drops off the agenda once it has been done on an earlier day.
                if !step.isHabit, let firstDone = done.min(), firstDone < day { continue }
                items.append(AgendaItem(
                    step: step,
                    planTitle: plan.title,
                    reelId: reel.id,
                    colorIndex: colorIndex,
                    isDone: done.contains(day),
                    momentum: StreakEngine.summary(done: done, frequency: step.frequency, today: day, calendar: calendar)
                ))
            }
        }
        return items.sorted { lhs, rhs in
            (lhs.step.startMinute ?? Int.max, lhs.step.sort) < (rhs.step.startMinute ?? Int.max, rhs.step.sort)
        }
    }

    /// 0...1 progress of a life area: planned reels count a little, kept habits count more.
    func progress(forArea areaId: UUID) -> Double {
        let areaReels = reels.filter { $0.areaId == areaId && $0.status == .planned }
        guard !areaReels.isEmpty else { return 0 }
        let reelIds = Set(areaReels.map(\.id))
        let stepIds = Set(plans.filter { reelIds.contains($0.reelId) }.flatMap { $0.steps.map(\.id) })
        let checks = logs.filter { stepIds.contains($0.stepId) }.count
        let raw = Double(areaReels.count) * 0.12 + Double(checks) * 0.03
        return min(1, raw)
    }

    /// Today's numbers across every plan, for the home screen and the widgets.
    func totals(on day: DayKey, calendar: Calendar = .current) -> (done: Int, planned: Int, bestRun: Int) {
        let items = agenda(on: day, calendar: calendar)
        let bestRun = items.map(\.momentum.run).max() ?? 0
        return (items.filter(\.isDone).count, items.count, bestRun)
    }

    /// Adds or removes today's check for a step. Returns true when the step is now done.
    @discardableResult
    mutating func toggle(stepId: UUID, on day: DayKey, now: Date = Date()) -> Bool {
        if let index = logs.firstIndex(where: { $0.stepId == stepId && $0.logDate == day }) {
            logs.remove(at: index)
            return false
        }
        logs.append(HabitLog(stepId: stepId, logDate: day, doneAt: now))
        return true
    }
}

/// Reads and writes the snapshot file.
public struct SnapshotStore: Sendable {
    public static let fileName = "quiblee-state.json"

    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// The store inside the shared App Group container, falling back to the app's own folder.
    public static func shared(fileManager: FileManager = .default) -> SnapshotStore {
        #if canImport(Darwin)
        if let container = fileManager.containerURL(forSecurityApplicationGroupIdentifier: InboxQueue.appGroup) {
            return SnapshotStore(fileURL: container.appendingPathComponent(fileName))
        }
        #endif
        let folder = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        return SnapshotStore(fileURL: folder.appendingPathComponent(fileName))
    }

    /// A missing file is a fresh install, not an error.
    public func load() throws -> AppSnapshot {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return AppSnapshot() }
        let data = try Data(contentsOf: fileURL)
        return try QuibleeJSON.decoder().decode(AppSnapshot.self, from: data)
    }

    public func save(_ snapshot: AppSnapshot) throws {
        let folder = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = try QuibleeJSON.encoder().encode(snapshot)
        try data.write(to: fileURL, options: .atomic)
    }
}
