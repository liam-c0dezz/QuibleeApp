import SwiftUI
import QuibleeCore

/// One step as a card: a round check, the step, and a small line saying when.
///
/// What a tap does is up to the screen: Today checks the step off, the plan screen opens the
/// step's focus sheet (pass `opensStep` to show a trailing chevron and say so to VoiceOver).
/// A done card turns sun yellow, and its check draws in from the left with a small pop.
/// Give `onOpen` to add a trailing arrow that opens the reel the step came from.
struct PlanStepCard: View {
    let title: String
    let caption: String
    let isDone: Bool
    var index: Int = 0
    var opensStep = false
    let onTap: () -> Void
    var onOpen: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var taps = 0

    private static let radius: CGFloat = 18
    private static let dotSize: CGFloat = 32

    var body: some View {
        HStack(spacing: QSpace.s) {
            Button {
                taps += 1
                onTap()
            } label: {
                label
            }
            .buttonStyle(QPressableStyle(haptic: nil, pressedScale: 0.97))
            .accessibilityLabel(title)
            .accessibilityValue(isDone ? "Done. \(caption)" : caption)
            .accessibilityHint(hint)
            .accessibilityAddTraits(isDone ? .isSelected : [])
            if let onOpen {
                openButton(onOpen)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 64)
        .background {
            RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                .fill(isDone ? QGradient.bright : QGradient.card)
                .shadow(color: QColor.ink.opacity(0.16), radius: 12, x: 0, y: 6)
        }
        .qSquash(trigger: taps, intensity: 0.5)
        .qAnimation(QMotion.bouncy, value: isDone, reduceMotion: reduceMotion)
        .qAppear(index: index)
    }

    private var hint: String {
        if opensStep { return "Opens the step" }
        return isDone ? "Marks it not done" : "Marks it done"
    }

    private var label: some View {
        HStack(spacing: QSpace.m) {
            dot
            VStack(alignment: .leading, spacing: QSpace.xs) {
                Text(title)
                    .qText(.bodyStrong, color: isDone ? QColor.ink : QColor.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(caption)
                    .qText(.label, color: isDone ? QColor.ink.opacity(0.75) : QColor.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if opensStep {
                QIconView(.chevronRight, size: 16)
                    .foregroundStyle(isDone ? QColor.ink : QColor.textMuted)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
    }

    /// The round check. When the step is done the dot fills, pops from small, and the check
    /// mark is wiped in from the left, so it reads as being drawn.
    private var dot: some View {
        Circle()
            .fill(isDone ? QColor.ink : QColor.mist.opacity(0.45))
            .frame(width: Self.dotSize, height: Self.dotSize)
            .overlay {
                QIconView(.check, size: 18)
                    .foregroundStyle(QColor.white)
                    .qReveal(isRevealed: isDone, edge: .leading)
            }
            .scaleEffect(isDone || reduceMotion ? 1 : 0.86)
            .qAnimation(QMotion.bouncy, value: isDone, reduceMotion: reduceMotion)
            .accessibilityHidden(true)
    }

    private func openButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            QIconView(.chevronRight, size: 18)
                .foregroundStyle(isDone ? QColor.ink : QColor.textSecondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(QPressableStyle(haptic: .navigate, pressedScale: 0.9))
        .accessibilityLabel("Open the reel for \(title)")
    }
}

/// The round 44 point icon button used for close and back on every sheet.
struct ScreenCircleButton: View {
    let icon: QIcon
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            QIconView(icon, size: 20)
                .foregroundStyle(QColor.textPrimary)
                .frame(width: 44, height: 44)
                .background(Circle().fill(QGradient.card))
                .contentShape(Circle())
        }
        .buttonStyle(QPressableStyle(haptic: .navigate, pressedScale: 0.9))
        .accessibilityLabel(label)
    }
}

extension PlanStep {
    /// The small line under a step: whether it repeats, when it starts and how long it takes.
    var whenLine: String {
        let time = startMinute.map(DayPlanner.clock) ?? anchor.title
        let parts: [String?] = [
            isHabit ? "Habit, \(frequency.label.lowercased())" : nil, time,
            DayPlanner.durationLabel(durationMinutes)
        ]
        return parts.compactMap { $0 }.joined(separator: " \u{00B7} ")
    }
}
