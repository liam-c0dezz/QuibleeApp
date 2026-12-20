import Foundation

/// Where the Supabase project lives.
///
/// In plain logic:
/// 1. Look for `Supabase.plist` in the app bundle (copy `Supabase.example.plist` and fill it in).
/// 2. If it is missing, or a value is empty or not an https URL, the app is "not configured"
///    and runs fully on the device with `LocalBackend`.
/// 3. The anon key is a public client key by design (row level security guards the data);
///    no secret is ever bundled.
struct SupabaseConfig: Equatable, Sendable {
    let url: URL
    let anonKey: String

    /// Reads the bundled plist. Returns nil when the app should stay on-device.
    static func load(bundle: Bundle = .main) -> SupabaseConfig? {
        guard let path = bundle.url(forResource: "Supabase", withExtension: "plist"),
              let data = try? Data(contentsOf: path),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil),
              let values = plist as? [String: Any] else { return nil }
        return make(url: values["url"] as? String, anonKey: values["anon_key"] as? String)
    }

    /// Validates the two values. Only an https URL with a host and a non-placeholder key pass.
    static func make(url rawURL: String?, anonKey rawKey: String?) -> SupabaseConfig? {
        let urlText = (rawURL ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let key = (rawKey ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, !key.hasPrefix("YOUR_"),
              let url = URL(string: urlText),
              url.scheme?.lowercased() == "https",
              let host = url.host, host.contains("."), !host.hasPrefix("your-") else { return nil }
        return SupabaseConfig(url: url, anonKey: key)
    }

    /// `https://<project>.supabase.co/functions/v1/<name>`
    func functionURL(_ name: String) -> URL {
        url.appendingPathComponent("functions/v1").appendingPathComponent(name)
    }

    /// `https://<project>.supabase.co/rest/v1/<table>` plus query items.
    func restURL(_ table: String, query: [URLQueryItem] = []) -> URL? {
        var components = URLComponents(
            url: url.appendingPathComponent("rest/v1").appendingPathComponent(table),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = query.isEmpty ? nil : query
        return components?.url
    }

    /// `https://<project>.supabase.co/auth/v1/<path>` plus query items.
    func authURL(_ path: String, query: [URLQueryItem] = []) -> URL? {
        var components = URLComponents(
            url: url.appendingPathComponent("auth/v1").appendingPathComponent(path),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = query.isEmpty ? nil : query
        return components?.url
    }
}
