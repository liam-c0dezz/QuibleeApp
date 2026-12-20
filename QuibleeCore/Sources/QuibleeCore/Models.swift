import Foundation

public enum ReelPlatform: String, Codable, CaseIterable, Sendable {
    case instagram, tiktok, youtube, other

    public var displayName: String {
        switch self {
        case .instagram: return "Instagram"
        case .tiktok: return "TikTok"
        case .youtube: return "YouTube"
        case .other: return "Link"
        }
    }
}

public enum ReelStatus: String, Codable, Sendable {
    /// Link saved, quiz not answered yet.
    case captured
    /// Quiz answered, plan not written yet.
    case quizzed
    /// Plan exists.
    case planned
    /// Saved without a plan because there is no pass, or this month's plans are used;
    /// gets its plan once the person has a pass with room.
    case waiting
    case archived
}

public enum PlanIntensity: String, Codable, CaseIterable, Sendable, Comparable {
    case light, steady, full

    public var rank: Int {
        switch self {
        case .light: return 0
        case .steady: return 1
        case .full: return 2
        }
    }

    public static func < (lhs: PlanIntensity, rhs: PlanIntensity) -> Bool {
        lhs.rank < rhs.rank
    }
}

public enum DayAnchor: String, Codable, CaseIterable, Sendable {
    case morning, midday, afternoon, evening, night, anytime

    /// Minutes after local midnight in which a step with this anchor prefers to start.
    public var window: Range<Int> {
        switch self {
        case .morning: return 420..<600
        case .midday: return 690..<810
        case .afternoon: return 840..<1020
        case .evening: return 1080..<1260
        case .night: return 1260..<1380
        case .anytime: return 540..<1260
        }
    }

    public var title: String {
        rawValue.prefix(1).uppercased() + rawValue.dropFirst()
    }
}

public struct HabitFrequency: Codable, Equatable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case daily
        case weekdays
        case timesPerWeek = "times_per_week"
    }

    public var kind: Kind
    /// Monday = 1 ... Sunday = 7. Only used when `kind == .weekdays`.
    public var days: [Int]?
    /// Only used when `kind == .timesPerWeek`.
    public var count: Int?

    public init(kind: Kind, days: [Int]? = nil, count: Int? = nil) {
        self.kind = kind
        self.days = days
        self.count = count
    }

    public static let daily = HabitFrequency(kind: .daily)

    public static func weekdays(_ days: [Int]) -> HabitFrequency {
        HabitFrequency(kind: .weekdays, days: days.filter { (1...7).contains($0) }.sorted())
    }

    public static func timesPerWeek(_ count: Int) -> HabitFrequency {
        HabitFrequency(kind: .timesPerWeek, count: min(max(count, 1), 7))
    }

    /// Whether the habit can be done on the given weekday (Monday = 1).
    public func isScheduled(weekday: Int) -> Bool {
        switch kind {
        case .daily, .timesPerWeek: return true
        case .weekdays: return (days ?? []).contains(weekday)
        }
    }

    /// How many scheduled days in a row may be missed before a run ends.
    public var forgivenMisses: Int {
        switch kind {
        case .daily, .weekdays: return 1
        case .timesPerWeek: return max(1, 7 - (count ?? 3))
        }
    }

    public var label: String {
        switch kind {
        case .daily: return "Every day"
        case .weekdays:
            let names = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
            return (days ?? []).compactMap { (1...7).contains($0) ? names[$0 - 1] : nil }.joined(separator: " ")
        case .timesPerWeek: return "\(count ?? 3) times a week"
        }
    }
}

public struct LifeArea: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var key: String
    public var title: String
    public var colorIndex: Int
    public var sort: Int

    public init(id: UUID = UUID(), key: String, title: String, colorIndex: Int, sort: Int) {
        self.id = id
        self.key = key
        self.title = title
        self.colorIndex = colorIndex
        self.sort = sort
    }

    enum CodingKeys: String, CodingKey {
        case id, key, title, sort
        case colorIndex = "color_index"
    }

    public static func makeDefaults() -> [LifeArea] {
        let pairs = [
            ("body", "Body"), ("mind", "Mind"), ("craft", "Craft"),
            ("home", "Home"), ("people", "People"), ("play", "Play")
        ]
        return pairs.enumerated().map { index, pair in
            LifeArea(key: pair.0, title: pair.1, colorIndex: index, sort: index)
        }
    }
}

public struct Reel: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var url: String
    public var platform: ReelPlatform
    public var externalId: String?
    public var author: String?
    public var caption: String?
    public var thumbnailUrl: String?
    public var userNote: String?
    public var status: ReelStatus
    public var importance: Int?
    public var intensity: PlanIntensity?
    public var areaId: UUID?
    public var quiz: [String: Int]?
    public var createdAt: Date

    public init(
        id: UUID = UUID(), url: String, platform: ReelPlatform, externalId: String? = nil,
        author: String? = nil, caption: String? = nil, thumbnailUrl: String? = nil,
        userNote: String? = nil, status: ReelStatus = .captured, importance: Int? = nil,
        intensity: PlanIntensity? = nil, areaId: UUID? = nil, quiz: [String: Int]? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.url = url
        self.platform = platform
        self.externalId = externalId
        self.author = author
        self.caption = caption
        self.thumbnailUrl = thumbnailUrl
        self.userNote = userNote
        self.status = status
        self.importance = importance
        self.intensity = intensity
        self.areaId = areaId
        self.quiz = quiz
        self.createdAt = createdAt
    }

    enum CodingKeys: String, CodingKey {
        case id, url, platform, author, caption, status, importance, intensity, quiz
        case externalId = "external_id"
        case thumbnailUrl = "thumbnail_url"
        case userNote = "user_note"
        case areaId = "area_id"
        case createdAt = "created_at"
    }

    /// The best short description available: the person's own note first, then the caption.
    public var subject: String {
        let source = [userNote, caption]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
        guard let source else { return "this idea" }
        let firstLine = source.split(whereSeparator: \.isNewline).first.map(String.init) ?? source
        return firstLine.count > 60 ? String(firstLine.prefix(57)) + "..." : firstLine
    }
}

public struct PlanStep: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var planId: UUID
    public var sort: Int
    public var title: String
    public var detail: String
    public var anchor: DayAnchor
    public var startMinute: Int?
    public var durationMinutes: Int
    public var isHabit: Bool
    public var frequency: HabitFrequency
    /// Set when the person moved the step to a later day; it stays off the agenda until then.
    public var snoozedUntil: DayKey?

    public init(
        id: UUID = UUID(), planId: UUID, sort: Int, title: String, detail: String = "",
        anchor: DayAnchor = .anytime, startMinute: Int? = nil, durationMinutes: Int = 10,
        isHabit: Bool = false, frequency: HabitFrequency = .daily, snoozedUntil: DayKey? = nil
    ) {
        self.id = id
        self.planId = planId
        self.sort = sort
        self.title = title
        self.detail = detail
        self.anchor = anchor
        self.startMinute = startMinute
        self.durationMinutes = durationMinutes
        self.isHabit = isHabit
        self.frequency = frequency
        self.snoozedUntil = snoozedUntil
    }

    enum CodingKeys: String, CodingKey {
        case id, sort, title, detail, anchor, frequency
        case snoozedUntil = "snoozed_until"
        case planId = "plan_id"
        case startMinute = "start_minute"
        case durationMinutes = "duration_minutes"
        case isHabit = "is_habit"
    }
}

public struct Plan: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var reelId: UUID
    public var title: String
    public var summary: String
    public var createdAt: Date
    public var steps: [PlanStep]

    public init(
        id: UUID = UUID(), reelId: UUID, title: String, summary: String,
        createdAt: Date = Date(), steps: [PlanStep] = []
    ) {
        self.id = id
        self.reelId = reelId
        self.title = title
        self.summary = summary
        self.createdAt = createdAt
        self.steps = steps
    }

    enum CodingKeys: String, CodingKey {
        case id, title, summary, steps
        case reelId = "reel_id"
        case createdAt = "created_at"
    }
}

public struct HabitLog: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var stepId: UUID
    public var logDate: DayKey
    public var doneAt: Date

    public init(id: UUID = UUID(), stepId: UUID, logDate: DayKey, doneAt: Date = Date()) {
        self.id = id
        self.stepId = stepId
        self.logDate = logDate
        self.doneAt = doneAt
    }

    enum CodingKeys: String, CodingKey {
        case id
        case stepId = "step_id"
        case logDate = "log_date"
        case doneAt = "done_at"
    }
}

/// What the person has paid for. Saving reels is always free; plans need a pass.
///
/// Tiers: free (no plans), starter (`Tier.starterMonthlyPlans` plans per calendar month),
/// unlimited (no cap). A paid tier only counts while `expiresAt` is in the future; a paid
/// tier without an end date is treated as not active, because every product is a subscription.
public struct Entitlement: Codable, Equatable, Sendable {
    public enum Tier: String, Codable, CaseIterable, Sendable {
        case free, starter, unlimited

        public static let starterMonthlyPlans = 10

        /// Plans per calendar month. Nil means no cap.
        public var monthlyPlanLimit: Int? {
            switch self {
            case .free: return 0
            case .starter: return Self.starterMonthlyPlans
            case .unlimited: return nil
            }
        }

        /// Higher is better; used to pick between two active passes.
        public var rank: Int {
            switch self {
            case .free: return 0
            case .starter: return 1
            case .unlimited: return 2
            }
        }

        /// The retired "plus" tier had no plan cap, so it reads as unlimited. Anything
        /// unknown reads as free, so an unexpected value can never unlock plans.
        public init(from decoder: Decoder) throws {
            let raw = try decoder.singleValueContainer().decode(String.self)
            if let tier = Tier(rawValue: raw) {
                self = tier
            } else {
                self = raw == "plus" ? .unlimited : .free
            }
        }
    }

    public var tier: Tier
    public var productId: String?
    public var expiresAt: Date?

    public init(tier: Tier = .free, productId: String? = nil, expiresAt: Date? = nil) {
        self.tier = tier
        self.productId = productId
        self.expiresAt = expiresAt
    }

    enum CodingKeys: String, CodingKey {
        case tier
        case productId = "product_id"
        case expiresAt = "expires_at"
    }

    public static let free = Entitlement()

    /// True for a paid tier whose end date is still ahead.
    public func isActive(now: Date = Date()) -> Bool {
        guard tier != .free, let expiresAt else { return false }
        return expiresAt > now
    }

    /// The tier that applies right now: the paid tier while active, otherwise free.
    public func effectiveTier(now: Date = Date()) -> Tier {
        isActive(now: now) ? tier : .free
    }
}
