import Foundation

/// What the app needs from a server. Two things implement it: the on-device `LocalBackend`
/// (always available) and the Supabase client in the app target.
public protocol ReelBackend: Sendable {
    /// Fills in what can be learned about the link (author, caption, thumbnail).
    func ingest(_ reel: Reel) async throws -> Reel
    /// Writes the plan for a reel whose quiz has been answered.
    func generatePlan(for reel: Reel, area: LifeArea?, quiz: [String: Int], busy: [Range<Int>]) async throws -> Plan
    /// Records or removes one day's check for a step.
    func setLog(_ log: HabitLog, done: Bool) async throws
    func fetchEntitlement() async throws -> Entitlement
    /// Hands a StoreKit signed transaction to the server and gets back what it unlocked.
    func syncEntitlement(signedTransaction: String) async throws -> Entitlement
    /// Permanently deletes everything the server holds for this person: their reels, plans,
    /// history, entitlement record and the account itself. Throws if the server did not
    /// confirm it, in which case nothing may be reported as erased.
    func deleteAccount() async throws
    /// True when everything runs on the phone. When false, the server is the only one that may
    /// decide whether a plan is written, so the app never writes one itself.
    var isLocal: Bool { get }
}

public extension ReelBackend {
    var isLocal: Bool { false }
}

public enum BackendError: Error, Equatable, Sendable {
    case notConfigured
    case notSignedIn
    /// The server refused to write a plan: no active pass, or this month's plans are used.
    case planLocked(PlanLockReason)
    /// The server only writes plans for Instagram, TikTok and YouTube links.
    case unsupportedLink
    case server(status: Int, message: String)
    case badResponse
}

/// Runs entirely on the phone. Used when Supabase is not set up. It writes whatever plan it is
/// asked for; `AppState` applies `PlanAllowance` before asking.
public struct LocalBackend: ReelBackend {
    public init() {}

    public var isLocal: Bool { true }

    public func ingest(_ reel: Reel) async throws -> Reel {
        reel
    }

    public func generatePlan(
        for reel: Reel, area: LifeArea?, quiz: [String: Int], busy: [Range<Int>]
    ) async throws -> Plan {
        guard !quiz.isEmpty else {
            return LocalPlanGenerator.makePlan(for: reel, area: area, intensity: reel.intensity ?? .light, busy: busy)
        }
        let result = QuizScoring.score(quiz)
        return LocalPlanGenerator.makePlan(
            for: reel, area: area, intensity: result.intensity, busy: busy,
            anchor: result.anchor, minutesCap: result.minutesPerDay
        )
    }

    public func setLog(_ log: HabitLog, done: Bool) async throws {}

    public func fetchEntitlement() async throws -> Entitlement {
        .free
    }

    public func syncEntitlement(signedTransaction: String) async throws -> Entitlement {
        throw BackendError.notConfigured
    }

    /// Nothing is kept on a server in this mode, so there is nothing to delete.
    public func deleteAccount() async throws {}
}
