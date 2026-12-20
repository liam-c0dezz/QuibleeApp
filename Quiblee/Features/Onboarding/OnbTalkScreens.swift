import SwiftUI

// The "talk" screens: Quib large in the middle with one line, and one button.

/// Screen 2: "Hi there! I am Quib!"
@MainActor
struct OnbHelloScreen: View {
    var body: some View {
        OnbTalkLayout("Hi there! I am Quib!", pose: .wave, size: 160, entrance: .drop) {
            OnbContinue()
        }
    }
}

/// Screen 3: what comes next.
@MainActor
struct OnbQuestionsIntroScreen: View {
    var body: some View {
        OnbTalkLayout(
            "**4 quick questions** to see if I can actually help you.", pose: .proud, size: 170, entrance: .near
        ) {
            OnbContinue()
        }
    }
}

/// Screen 6: after two questions, the weekly number counts up inside the bubble.
@MainActor
struct OnbWeeklyScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        OnbTalkLayout(
            "About **{n} a week**. That is a lot of good intentions.",
            pose: .think, size: 150, entrance: .loop, count: model.read.weekSaved
        ) {
            OnbContinue()
        }
    }
}

/// Screen 14: the last screen. "Open Quiblee" saves everything and opens the app.
@MainActor
struct OnbReadyScreen: View {
    private let onFinish: () -> Void

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
    }

    var body: some View {
        OnbTalkLayout(
            "That is everything I need. **Send me your first reel!**", pose: .cheer, size: 180, entrance: .spin
        ) {
            QPillButton("Open Quiblee", haptic: nil, action: onFinish)
                .onbShine()
        }
    }
}
