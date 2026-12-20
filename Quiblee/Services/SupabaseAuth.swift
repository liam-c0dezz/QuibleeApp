import Foundation
import QuibleeCore

/// Keeps one Supabase Auth session alive for the app.
///
/// In plain logic:
/// 1. If a session is saved in the Keychain and still fresh, use its access token.
/// 2. If it is about to expire, trade the refresh token for a new one.
/// 3. If there is no session, or the refresh token is rejected, sign in anonymously.
/// 4. Only one sign-in or refresh runs at a time; other callers wait for it.
///
/// Endpoints (standard Supabase Auth): `POST /auth/v1/signup` with an empty body creates an
/// anonymous user when anonymous sign-ins are enabled; `POST /auth/v1/token?grant_type=refresh_token`
/// refreshes. Sign in with Apple can later link to the same user from the account screen.
actor SupabaseAuth {
    struct StoredSession: Codable, Equatable, Sendable {
        var accessToken: String
        var refreshToken: String
        var expiresAt: Date
        var userId: UUID?
    }

    private struct TokenResponse: Decodable {
        struct User: Decodable { let id: UUID? }
        let accessToken: String
        let refreshToken: String
        let expiresIn: Double?
        let expiresAt: Double?
        let user: User?

        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case refreshToken = "refresh_token"
            case expiresIn = "expires_in"
            case expiresAt = "expires_at"
            case user
        }
    }

    private static let account = "session"
    /// Refresh this many seconds before the token actually expires.
    private static let refreshMargin: TimeInterval = 90
    private static let timeout: TimeInterval = 15

    private let config: SupabaseConfig
    private let keychain: KeychainStore
    private let http: URLSession
    private var session: StoredSession?
    private var pending: Task<StoredSession, Error>?

    init(config: SupabaseConfig, keychain: KeychainStore = KeychainStore(), http: URLSession = .shared) {
        self.config = config
        self.keychain = keychain
        self.http = http
        if let data = keychain.read(Self.account) {
            self.session = try? JSONDecoder().decode(StoredSession.self, from: data)
        }
    }

    /// A valid access token, signing in or refreshing first when needed.
    func accessToken() async throws -> String {
        if let session, session.expiresAt.timeIntervalSinceNow > Self.refreshMargin {
            return session.accessToken
        }
        return try await renew().accessToken
    }

    /// The signed-in user's id, if known. Used as the StoreKit `appAccountToken`.
    func userId() async -> UUID? {
        if session == nil { _ = try? await renew() }
        return session?.userId
    }

    /// Call after a 401: the next request will refresh.
    func invalidate() {
        session?.expiresAt = .distantPast
    }

    /// True when this phone holds a saved session, so a server account may exist for it.
    var hasSession: Bool { session != nil }

    /// Forgets the session, in memory and in the Keychain. The next call signs in afresh.
    func signOut() {
        session = nil
        keychain.remove(Self.account)
    }

    private func renew() async throws -> StoredSession {
        if let pending { return try await pending.value }
        let current = session
        let task = Task { () throws -> StoredSession in
            if let current, let refreshed = try await refresh(current) {
                return refreshed
            }
            return try await signInAnonymously()
        }
        pending = task
        defer { pending = nil }
        let fresh = try await task.value
        store(fresh)
        return fresh
    }

    /// Returns nil when the refresh token was rejected (then a new anonymous sign-in follows).
    private func refresh(_ current: StoredSession) async throws -> StoredSession? {
        guard let url = config.authURL("token", query: [URLQueryItem(name: "grant_type", value: "refresh_token")]) else {
            throw BackendError.notConfigured
        }
        let body = try JSONEncoder().encode(["refresh_token": current.refreshToken])
        let (data, status) = try await post(url, body: body)
        if status == 400 || status == 401 { return nil }
        guard (200..<300).contains(status) else { throw BackendError.server(status: status, message: "Sign-in is not available right now.") }
        return try makeSession(from: data, fallbackUser: current.userId)
    }

    private func signInAnonymously() async throws -> StoredSession {
        guard let url = config.authURL("signup") else { throw BackendError.notConfigured }
        let (data, status) = try await post(url, body: Data("{}".utf8))
        guard (200..<300).contains(status) else {
            throw status == 422 || status == 400 ? BackendError.notConfigured : BackendError.notSignedIn
        }
        return try makeSession(from: data, fallbackUser: nil)
    }

    private func post(_ url: URL, body: Data) async throws -> (Data, Int) {
        var request = URLRequest(url: url, timeoutInterval: Self.timeout)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(config.anonKey, forHTTPHeaderField: "apikey")
        request.httpBody = body
        let (data, response) = try await http.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }

    private func makeSession(from data: Data, fallbackUser: UUID?) throws -> StoredSession {
        guard let token = try? JSONDecoder().decode(TokenResponse.self, from: data),
              !token.accessToken.isEmpty, !token.refreshToken.isEmpty else { throw BackendError.badResponse }
        let expiry: Date
        if let at = token.expiresAt {
            expiry = Date(timeIntervalSince1970: at)
        } else {
            expiry = Date().addingTimeInterval(token.expiresIn ?? 3600)
        }
        return StoredSession(
            accessToken: token.accessToken, refreshToken: token.refreshToken,
            expiresAt: expiry, userId: token.user?.id ?? fallbackUser
        )
    }

    private func store(_ fresh: StoredSession) {
        session = fresh
        if let data = try? JSONEncoder().encode(fresh) {
            keychain.write(data, for: Self.account)
        }
    }
}
