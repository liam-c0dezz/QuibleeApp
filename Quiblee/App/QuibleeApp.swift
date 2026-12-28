import SwiftUI
import QuibleeCore

@main
struct QuibleeApp: App {
    @State private var app: AppState
    @State private var store = StoreService()
    private let backend: ReelBackend

    init() {
        let backend = BackendFactory.make()
        self.backend = backend
        _app = State(initialValue: AppState(backend: backend))
        // Settings stores the haptics choice under this key; honour it from the first frame.
        if UserDefaults.standard.object(forKey: "haptics.on") != nil {
            QHaptics.shared.isEnabled = UserDefaults.standard.bool(forKey: "haptics.on")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(store)
                .preferredColorScheme(.light)
                .tint(QColor.blue)
                .task { await store.start(app: app, backend: backend) }
                .onOpenURL { url in DeepLink.handle(url, app: app) }
        }
    }
}

/// Links that open the app: `quiblee://add?url=<a reel link>`. The Shortcuts action and the
/// widgets use it. Anything else is ignored.
enum DeepLink {
    static let scheme = "quiblee"
    private static let maxLength = 2048

    @MainActor
    static func handle(_ url: URL, app: AppState) {
        guard url.scheme?.lowercased() == scheme, url.host?.lowercased() == "add" else { return }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard let link = items.first(where: { $0.name == "url" })?.value,
              !link.isEmpty, link.count <= maxLength else { return }
        // `capture` only accepts text that contains a real http(s) link, so this cannot be
        // used to push arbitrary content into the app.
        if app.capture(text: link) == nil {
            app.toast = "That link doesn't look like a reel."
        }
    }
}
