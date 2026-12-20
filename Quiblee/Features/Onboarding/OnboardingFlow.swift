import SwiftUI
import QuibleeCore

/// The first-run flow: fifteen short screens, no typing, no account, no skip. After the splash
/// and the welcome it alternates between Quib talking in the middle of the screen and a
/// question with Quib small in a top corner.
///
/// Quib is drawn once, above everything, and flies from his spot on one screen to his spot on
/// the next (see `OnbQuibStage`). When the flow ends it saves the answers, the starting area and
/// the time of day, then calls `AppState.completeOnboarding(name:)`; the top level view swaps
/// to the app.
@MainActor
struct OnboardingFlow: View {
    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var model = OnboardingModel()

    /// How far a new screen slides in from, in points.
    private static let slide: CGFloat = 36

    init() {}

    var body: some View {
        ZStack(alignment: .top) {
            QGround()
            screen(model.screen)
                .environment(\.onbScreen, model.screen)
                .id(model.screen)
                .transition(screenTransition)
            if model.screen.showsHeader {
                OnbHeader()
                    .transition(.opacity)
            }
        }
        .animation(QMotion.reduced(QMotion.spring, reduceMotion: reduceMotion), value: model.screen)
        .overlayPreferenceValue(OnbQuibMarkKey.self) { marks in
            OnbQuibStage(marks: marks)
        }
        .environment(model)
    }

    /// New screens slide in from the trailing side going forward and from the leading side
    /// going back; the old screen fades.
    private var screenTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        let towardTrailing: CGFloat = layoutDirection == .rightToLeft ? -1 : 1
        let side: CGFloat = model.direction == .forward ? towardTrailing : -towardTrailing
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(x: side * Self.slide)),
            removal: .opacity
        )
    }

    @ViewBuilder
    private func screen(_ screen: OnbScreen) -> some View {
        switch screen {
        case .splash: OnbSplashScreen()
        case .welcome: OnbWelcomeScreen()
        case .hello: OnbHelloScreen()
        case .questionsIntro: OnbQuestionsIntroScreen()
        case .question1: OnbQuestionScreen(index: 0)
        case .question2: OnbQuestionScreen(index: 1)
        case .weekly: OnbWeeklyScreen()
        case .question3: OnbQuestionScreen(index: 2)
        case .question4: OnbQuestionScreen(index: 3)
        case .reading: OnbReadingScreen()
        case .read: OnbReadScreen()
        case .demo: OnbDemoScreen()
        case .area: OnbAreaScreen()
        case .slot: OnbSlotScreen()
        case .ready: OnbReadyScreen(onFinish: finish)
        }
    }

    /// Saves what the person told us and opens the app.
    private func finish() {
        QHaptics.shared.play(.reelLanded)
        if let answers = model.answers {
            app.saveOnboardingAnswers(answers)
        }
        if let index = model.area, OnbAreaChoice.all.indices.contains(index) {
            let key = OnbAreaChoice.all[index].key
            app.setStartingArea(app.areas.first { $0.key == key }?.id)
        }
        if let index = model.slot, OnbSlot.all.indices.contains(index) {
            app.setPreferredAnchor(OnbSlot.all[index].anchor)
        }
        app.completeOnboarding(name: app.displayName)
    }
}
