import SwiftUI
import QuibleeCore

/// Optional first page when a reel arrived with no caption and no note:
/// one line, in the person's own words, about what the reel is.
@MainActor
struct QuizNotePage: View {
    @Binding var text: String
    let platform: ReelPlatform
    let onDone: () -> Void
    let onSkip: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focused: Bool
    @State private var nudges = 0

    private static let limit = 140
    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: QSpace.l) {
            Text("One line is enough. It names the plan.")
                .qText(.body, color: QColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .qAppear(index: 0)
            Text("What is this reel about?")
                .qText(.title, color: QColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .qAppear(index: 1)
            VStack(alignment: .leading, spacing: QSpace.s) {
                Text("From \(platform.displayName)")
                    .qText(.label, color: QColor.textSecondary)
                field
                Text("\(trimmed.count) / \(Self.limit)")
                    .qText(.label, color: trimmed.count > Self.limit - 20 ? QColor.bright : QColor.textMuted)
                    .qCountUp(Double(trimmed.count))
            }
            .qAppear(index: 2)

            Spacer(minLength: QSpace.l)

            QPillButton("That is it", icon: .arrowRight) { done() }
                .opacity(trimmed.isEmpty ? 0.5 : 1)
                .qAnimation(QMotion.snap, value: trimmed.isEmpty, reduceMotion: reduceMotion)
            QPillButton("Skip, just ask the questions", style: .quiet) { onSkip() }
        }
        .onAppear { focused = true }
    }

    private var field: some View {
        TextField(
            "", text: $text,
            prompt: Text("a 10 minute stretch for my back").foregroundColor(QColor.textMuted), axis: .vertical
        )
        .font(QType.body)
        .foregroundStyle(QColor.textPrimary)
        .tint(QColor.blueLight)
        .lineLimit(1...3)
        .focused($focused)
        .submitLabel(.done)
        .onSubmit(done)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(QGradient.card))
        .qShake(trigger: nudges)
        .onChange(of: text) { _, value in
            if value.count > Self.limit { text = String(value.prefix(Self.limit)) }
        }
        .accessibilityLabel("What the reel is about")
    }

    private func done() {
        guard !trimmed.isEmpty else {
            nudges += 1
            QHaptics.shared.play(.warning)
            return
        }
        focused = false
        onDone()
    }
}
