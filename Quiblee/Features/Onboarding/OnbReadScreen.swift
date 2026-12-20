import SwiftUI
import QuibleeCore

/// Screen 10: the motivation read. Quib, on the trailing side, says what the answers suggest;
/// the saver type, three numbers that count up and a bar that fills to the share that goes
/// nowhere.
@MainActor
struct OnbReadScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isFilled = false

    var body: some View {
        let read = model.read
        OnbAskLayout(read.kind.line, pose: read.kind.quibPose, onTrailing: true) {
            VStack(alignment: .leading, spacing: QSpace.s) {
                OnbKicker("Your motivation read", color: QColor.blueLight)
                OnbHeading(read.kind.typeName)
            }
            .qAppear(index: 1)
            HStack(spacing: QSpace.m) {
                stat(read.weekSaved, suffix: "", caption: "reels saved a week")
                stat(read.actedPercent, suffix: "%", caption: "you act on")
            }
            .qAppear(index: 2)
            lostCard(read)
                .qAppear(index: 3)
            Text("Estimates from your four answers, not measurements.")
                .qText(.caption)
                .fixedSize(horizontal: false, vertical: true)
                .qAppear(index: 4)
        } actions: {
            OnbContinue("Show me the fix")
        }
        .onAppear {
            withAnimation(QMotion.reduced(QMotion.heavy.delay(0.4), reduceMotion: reduceMotion)) {
                isFilled = true
            }
        }
    }

    private func stat(_ value: Int, suffix: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: QSpace.xs + QSpace.xxs) {
            OnbCountUp(value, suffix: suffix)
                .qText(.title)
            Text(caption)
                .qText(.caption)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(QSpace.m)
        .background {
            RoundedRectangle(cornerRadius: OnbLayout.cardRadius, style: .continuous)
                .fill(QGradient.card)
        }
        .accessibilityElement(children: .combine)
    }

    private func lostCard(_ read: MotivationRead) -> some View {
        VStack(alignment: .leading, spacing: QSpace.m) {
            HStack(alignment: .firstTextBaseline, spacing: QSpace.s) {
                OnbCountUp(read.lostPerWeek)
                    .qText(.title)
                Text("a week that go nowhere")
                    .qText(.body, color: QColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            OnbFillBar(value: isFilled ? Double(100 - read.actedPercent) / 100 : 0, fill: QGradient.bright)
                .accessibilityLabel("Share that goes nowhere")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(QSpace.m)
        .background {
            RoundedRectangle(cornerRadius: OnbLayout.cardRadius, style: .continuous)
                .fill(QGradient.card)
        }
    }
}
