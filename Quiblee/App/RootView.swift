import SwiftUI
import QuibleeCore

/// Decides what is on screen: the onboarding first, then the map. Every sheet after onboarding
/// (the quiz, the paywall, the focus, step-done and plan-ready sheets) opens from the map; the
/// toast sits above everything.
@MainActor
struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            QGround()
            if app.onboardingDone {
                HomeScreen()
                    .transition(.opacity.combined(with: .scale(scale: 1.04)))
            } else {
                OnboardingFlow()
                    .transition(.opacity)
            }
        }
        .animation(QMotion.reduced(QMotion.monument, reduceMotion: reduceMotion), value: app.onboardingDone)
        .qToast(isPresented: toastShown, message: app.toast ?? "")
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            Task { await app.refresh() }
        }
    }

    private var toastShown: Binding<Bool> {
        Binding(
            get: { app.toast != nil },
            set: { shown in if !shown { app.toast = nil } }
        )
    }
}
