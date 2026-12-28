import SwiftUI

/// The three steps for sending a reel to Quiblee from another app, as numbered frosted cards
/// with ink text.
///
/// 1. Tap Share on the reel. 2. Tap Share to, then Quiblee. 3. Say how much it matters, then
/// tap Save it. Reused by the add sheet and by Today's empty state (`compact` makes it smaller).
@MainActor
struct ShareHowTo: View {
    private let compact: Bool

    init(compact: Bool = false) {
        self.compact = compact
    }

    private struct Step: Identifiable {
        let id: Int
        let icon: QIcon
        let title: String
        let detail: String

        var number: String { String(format: "%02d", id) }
    }

    private static let steps = [
        Step(id: 1, icon: .paperAirplane, title: "Tap Share on the reel", detail: "In Instagram, TikTok or YouTube"),
        Step(id: 2, icon: .arrowUpOnSquare, title: "Tap Share to, then Quiblee", detail: "Under More the first time"),
        Step(id: 3, icon: .check, title: "Say how much it matters", detail: "Then tap Save it")
    ]

    var body: some View {
        VStack(spacing: compact ? 10 : 12) {
            ForEach(Self.steps) { step in
                card(step)
                    .qAppear(index: step.id)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("How to share a reel to Quiblee")
    }

    private func card(_ step: Step) -> some View {
        HStack(spacing: 16) {
            Text(step.number)
                .qText(compact ? .mono : .title, color: QColor.blueDeep)
                .monospacedDigit()
                .frame(width: 42, alignment: .leading)
            VStack(alignment: .leading, spacing: QSpace.xs) {
                Text(step.title)
                    .qText(.bodyStrong, color: QColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(step.detail)
                    .qText(.caption, color: QColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            QIconView(step.icon, size: 24)
                .foregroundStyle(QColor.textPrimary)
        }
        .padding(compact ? 14 : 16)
        .background {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(QGradient.card)
                .shadow(color: QColor.ink.opacity(0.12), radius: 10, x: 0, y: 5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(step.id): \(step.title). \(step.detail)")
    }
}
