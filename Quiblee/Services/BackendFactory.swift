import Foundation
import QuibleeCore

/// Picks the backend once at launch.
///
/// If `Supabase.plist` is bundled and valid, talk to Supabase. Otherwise run on the device.
/// Either way every action works offline, because `AppState` falls back to the device on failure.
enum BackendFactory {
    static func make() -> ReelBackend {
        guard let config = SupabaseConfig.load() else { return LocalBackend() }
        return SupabaseBackend(config: config)
    }

    /// True when a Supabase project is bundled. Settings uses it to say where plans are written.
    static var isConfigured: Bool {
        SupabaseConfig.load() != nil
    }
}
