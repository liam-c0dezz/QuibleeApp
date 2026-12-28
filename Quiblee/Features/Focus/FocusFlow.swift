import SwiftUI
import QuibleeCore

/// The focus sheet for one step: a real timer, Done, "Make it smaller", "Not today" and the
/// original reel. Done checks the step and turns the sheet into the step-done sheet.
@MainActor
struct StepFocusSheet: View {
    private let stepId: UUID

    init(stepId: UUID) {
        self.stepId = stepId
    }

    var body: some View {
        FocusFlow(start: .focus(stepId: stepId))
    }
}

/// After a step is checked: progress pips, then the next drop or "Sky cleared."
@MainActor
struct StepDoneSheet: View {
    private let reelId: UUID

    init(reelId: UUID) {
        self.reelId = reelId
    }

    var body: some View {
        FocusFlow(start: .done(reelId: reelId))
    }
}

/// Shown once, after the first plan is written: the first step, a daily nudge, and a way in.
@MainActor
struct PlanReadySheet: View {
    private let reelId: UUID

    init(reelId: UUID) {
        self.reelId = reelId
    }

    var body: some View {
        FocusFlow(start: .ready(reelId: reelId))
    }
}

/// Which pane the sheet shows. The three panes lead into each other inside one sheet.
enum FocusStage: Equatable {
    case focus(stepId: UUID)
    case done(reelId: UUID)
    case ready(reelId: UUID)

    /// Changes whenever the pane changes, so the slide plays between panes.
    var key: String {
        switch self {
        case .focus(let id): return "focus-\(id.uuidString)"
        case .done(let id): return "done-\(id.uuidString)"
        case .ready(let id): return "ready-\(id.uuidString)"
        }
    }
}

/// Hosts the panes and the sheet's chrome: grab bar, clear-sky background, corner radius.
@MainActor
struct FocusFlow: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.focusOpenProgress) private var openProgress
    @State private var stage: FocusStage

    init(start: FocusStage) {
        _stage = State(initialValue: start)
    }

    var body: some View {
        VStack(spacing: 0) {
            Capsule(style: .continuous)
                .fill(QColor.ink.opacity(0.22))
                .frame(width: 40, height: 5)
                .padding(.top, QSpace.m)
                .accessibilityHidden(true)
            ScrollView(.vertical, showsIndicators: false) {
                pane
                    .id(stage.key)
                    .transition(paneTransition)
                    .padding(.horizontal, QSpace.margin)
                    .padding(.top, QSpace.l)
                    .padding(.bottom, QSpace.xl)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .animation(QMotion.reduced(QMotion.heavy, reduceMotion: reduceMotion), value: stage)
        .background(QGround())
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(28)
        .presentationBackground(QGradient.ground)
    }

    @ViewBuilder
    private var pane: some View {
        switch stage {
        case .focus(let stepId):
            StepFocusPane(stepId: stepId, onClose: close, onDone: { reelId in go(.done(reelId: reelId)) })
        case .done(let reelId):
            StepDonePane(
                reelId: reelId, onClose: close,
                onNext: { stepId in go(.focus(stepId: stepId)) },
                onProgress: seeProgress
            )
        case .ready(let reelId):
            PlanReadyPane(reelId: reelId, onClose: close, onStart: { stepId in go(.focus(stepId: stepId)) })
        }
    }

    private var paneTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)
        )
    }

    private func go(_ next: FocusStage) {
        qWithAnimation(QMotion.heavy, reduceMotion: reduceMotion) { stage = next }
    }

    private func close() {
        QHaptics.shared.play(.navigate)
        dismiss()
    }

    private func seeProgress() {
        QHaptics.shared.play(.navigate)
        let open = openProgress
        dismiss()
        open?()
    }
}
