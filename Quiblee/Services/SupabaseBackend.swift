import Foundation
import QuibleeCore

/// Talks to the Quiblee Supabase project, exactly as `docs/API_CONTRACT.md` describes.
///
/// In plain logic:
/// - Every call carries the anon key and a fresh access token (anonymous sign-in on first use).
/// - Edge function answers come in an envelope `{ ok, data, error }`.
/// - 402 `plan_locked` becomes `BackendError.planLocked(reason)` (`no_pass` or `monthly_limit`);
///   every other failure becomes `BackendError.server` with a message that is safe to show.
/// - The server is the only one that decides whether a plan is written. `AppState` never writes
///   a plan on the phone while this backend is in use, so a failure here leaves the reel's
///   answers saved and the plan unwritten until a retry succeeds.
/// - A 401 refreshes the session once and retries once.
final class SupabaseBackend: ReelBackend {
    private let config: SupabaseConfig
    private let auth: SupabaseAuth
    private let http: URLSession

    private static let functionTimeout: TimeInterval = 20
    /// Writing a plan may wait on the model; the server itself gives up and falls back earlier.
    private static let planTimeout: TimeInterval = 45
    private static let restTimeout: TimeInterval = 12

    init(config: SupabaseConfig, http: URLSession = .shared) {
        self.config = config
        self.http = http
        self.auth = SupabaseAuth(config: config, http: http)
    }

    /// The Supabase user id, for StoreKit's `appAccountToken`.
    func userId() async -> UUID? {
        await auth.userId()
    }

    // MARK: ReelBackend

    func ingest(_ reel: Reel) async throws -> Reel {
        // The server only accepts Instagram, TikTok and YouTube hosts.
        guard reel.platform != .other else { return reel }
        let body = IngestRequest(url: reel.url, note: reel.userNote.map { String($0.prefix(500)) }, id: reel.id)
        let reply: IngestReply = try await callFunction("ingest-reel", body: body, timeout: Self.functionTimeout)
        return reply.reel
    }

    func generatePlan(
        for reel: Reel, area: LifeArea?, quiz: [String: Int], busy: [Range<Int>]
    ) async throws -> Plan {
        // The server only ingests Instagram, TikTok and YouTube links, so it cannot plan others.
        guard reel.platform != .other else { throw BackendError.unsupportedLink }
        // Make sure the server knows the reel. Idempotent: an existing id or video comes back as is.
        let stored = try await ingest(reel)
        let body = PlanRequest(reelId: stored.id, quiz: QuizScoring.normalized(quiz), planId: UUID())
        let reply: PlanReply = try await callFunction("generate-plan", body: body, timeout: Self.planTimeout)
        var plan = reply.plan
        // The server may have matched an earlier copy of the same video; the device keeps its own id.
        plan.reelId = reel.id
        plan.steps.sort { $0.sort < $1.sort }
        return plan
    }

    func setLog(_ log: HabitLog, done: Bool) async throws {
        if done {
            guard let url = config.restURL("habit_logs", query: [URLQueryItem(name: "on_conflict", value: "step_id,log_date")]) else {
                throw BackendError.notConfigured
            }
            let body = try QuibleeJSON.encoder().encode(log)
            _ = try await rest(url, method: "POST", body: body, prefer: "resolution=merge-duplicates,return=representation")
        } else {
            let query = [
                URLQueryItem(name: "step_id", value: "eq.\(log.stepId.uuidString.lowercased())"),
                URLQueryItem(name: "log_date", value: "eq.\(log.logDate.string)")
            ]
            guard let url = config.restURL("habit_logs", query: query) else { throw BackendError.notConfigured }
            _ = try await rest(url, method: "DELETE", body: nil, prefer: "return=minimal")
        }
    }

    func fetchEntitlement() async throws -> Entitlement {
        let query = [URLQueryItem(name: "select", value: "tier,product_id,expires_at")]
        guard let url = config.restURL("entitlements", query: query) else { throw BackendError.notConfigured }
        let data = try await rest(url, method: "GET", body: nil, prefer: nil)
        guard let rows = try? QuibleeJSON.decoder().decode([Entitlement].self, from: data) else {
            throw BackendError.badResponse
        }
        return rows.first ?? .free
    }

    func syncEntitlement(signedTransaction: String) async throws -> Entitlement {
        let trimmed = signedTransaction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.utf8.count <= 16_384 else {
            throw BackendError.server(status: 400, message: "That purchase could not be read.")
        }
        let reply: EntitlementReply = try await callFunction(
            "sync-entitlement", body: SyncRequest(signedTransaction: trimmed), timeout: Self.functionTimeout
        )
        return reply.entitlement
    }

    /// Asks the server to delete this person's account and every row that belongs to it, then
    /// forgets the saved session. The server decides who is deleted from the access token alone.
    /// If this phone never signed in there is no server account, so there is nothing to delete.
    /// The session is only forgotten after the server has confirmed the deletion.
    func deleteAccount() async throws {
        guard await auth.hasSession else { return }
        let reply: DeleteAccountReply = try await callFunction(
            "delete-account", body: EmptyBody(), timeout: Self.functionTimeout
        )
        guard reply.deleted else { throw BackendError.badResponse }
        await auth.signOut()
    }

    // MARK: Transport

    private func callFunction<Body: Encodable, Reply: Decodable>(
        _ name: String, body: Body, timeout: TimeInterval
    ) async throws -> Reply {
        let payload = try QuibleeJSON.encoder().encode(body)
        let (data, status) = try await send(config.functionURL(name), method: "POST", body: payload, prefer: nil, timeout: timeout)
        let decoder = QuibleeJSON.decoder()
        if (200..<300).contains(status) {
            guard let envelope = try? decoder.decode(Envelope<Reply>.self, from: data),
                  envelope.ok, let value = envelope.data else { throw BackendError.badResponse }
            return value
        }
        let failure = try? decoder.decode(FailureEnvelope.self, from: data)
        if status == 402 || failure?.error?.code == Self.planLockedCode {
            // An unreadable reason still refuses: it can never unlock anything.
            let reason = failure?.data?.reason.flatMap(PlanLockReason.init(rawValue:)) ?? .noPass
            throw BackendError.planLocked(reason)
        }
        throw BackendError.server(status: status, message: failure?.error?.message ?? Self.genericMessage)
    }

    private func rest(_ url: URL, method: String, body: Data?, prefer: String?) async throws -> Data {
        let (data, status) = try await send(url, method: method, body: body, prefer: prefer, timeout: Self.restTimeout)
        guard (200..<300).contains(status) else {
            throw BackendError.server(status: status, message: Self.genericMessage)
        }
        return data
    }

    /// One request, with one retry after refreshing the session on 401.
    private func send(
        _ url: URL, method: String, body: Data?, prefer: String?, timeout: TimeInterval
    ) async throws -> (Data, Int) {
        for attempt in 0..<2 {
            let token = try await auth.accessToken()
            var request = URLRequest(url: url, timeoutInterval: timeout)
            request.httpMethod = method
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.setValue(config.anonKey, forHTTPHeaderField: "apikey")
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            if let prefer { request.setValue(prefer, forHTTPHeaderField: "Prefer") }

            let result: (Data, URLResponse)
            do {
                result = try await http.data(for: request)
            } catch {
                throw BackendError.server(status: 0, message: "No connection. Quiblee keeps working on the phone.")
            }
            let (data, response) = result
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 401, attempt == 0 {
                await auth.invalidate()
                continue
            }
            if status == 401 { throw BackendError.notSignedIn }
            return (data, status)
        }
        throw BackendError.notSignedIn
    }

    private static let genericMessage = "Something went wrong on our side. Try again in a moment."
    private static let planLockedCode = "plan_locked"
}

// MARK: Wire shapes (API_CONTRACT.md section 5)

private struct Envelope<Value: Decodable>: Decodable {
    let ok: Bool
    let data: Value?
}

private struct FailureEnvelope: Decodable {
    struct Failure: Decodable {
        let code: String
        let message: String
    }
    /// Extra detail some failures carry, such as `reason` for `plan_locked`.
    struct Detail: Decodable {
        let reason: String?
    }
    let ok: Bool
    let error: Failure?
    let data: Detail?
}

private struct IngestRequest: Encodable {
    let url: String
    let note: String?
    let id: UUID
}

private struct IngestReply: Decodable {
    let reel: Reel
}

private struct PlanRequest: Encodable {
    let reelId: UUID
    let quiz: [String: Int]
    let planId: UUID

    enum CodingKeys: String, CodingKey {
        case reelId = "reel_id"
        case quiz
        case planId = "plan_id"
    }
}

private struct PlanReply: Decodable {
    let plan: Plan
}

private struct SyncRequest: Encodable {
    let signedTransaction: String

    enum CodingKeys: String, CodingKey {
        case signedTransaction = "signed_transaction"
    }
}

private struct EntitlementReply: Decodable {
    let entitlement: Entitlement
}

private struct EmptyBody: Encodable {}

private struct DeleteAccountReply: Decodable {
    let deleted: Bool
}
