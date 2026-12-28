import SwiftUI
import WidgetKit
import QuibleeCore

/// Small widget: the next thing to do, with a big check button, on a frosted panel over a
/// sky. The sky is the rain tone while a step is due and clear once the day is done or empty.
struct NextStepWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "app.quiblee.next-step", provider: QuibleeTimelineProvider()) { entry in
            NextStepView(entry: entry)
                .containerBackground(for: .widget) { WidgetSky.current(for: entry).gradient }
        }
        .contentMarginsDisabled()
        .configurationDisplayName("Next step")
        .description("The one next step from your plans, with a button to check it off.")
        .supportedFamilies([.systemSmall])
    }
}

struct NextStepView: View {
    let entry: QuibleeEntry

    var body: some View {
        Group {
            if let next = entry.next {
                NextStepCard(step: next, reelName: entry.reel(for: next)?.name, isFinished: false)
            } else if entry.isAllDone, let last = entry.lastDone {
                NextStepCard(step: last, reelName: "Done for today", isFinished: true)
            } else {
                NextStepEmpty()
            }
        }
        .widgetPanel()
    }
}

/// The reel's name, the step in bold, its minutes and the check button, all in ink.
/// When everything is done the last step is shown struck through with a sun-yellow check;
/// tapping it un-checks that step.
private struct NextStepCard: View {
    let step: WidgetStep
    let reelName: String?
    let isFinished: Bool

    private static let checkDiameter: CGFloat = 40

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            WidgetLabel(reelName ?? "Next step")
            Text(step.title)
                .font(.system(.subheadline, design: .default, weight: .bold))
                .foregroundStyle(isFinished ? QColor.textSecondary : QColor.textPrimary)
                .lineLimit(3)
                .minimumScaleFactor(0.75)
                .strikethrough(isFinished, color: QColor.ink.opacity(0.5))
                .invalidatableContent()
            Spacer(minLength: 0)
            HStack(alignment: .center, spacing: 8) {
                Text(DayPlanner.durationLabel(step.minutes))
                    .font(.system(.caption, design: .monospaced, weight: .semibold))
                    .foregroundStyle(QColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Button(intent: ToggleStepIntent(stepId: step.id)) {
                    WidgetCheck(isDone: step.isDone, diameter: Self.checkDiameter)
                        .invalidatableContent()
                }
                .buttonStyle(.plain)
                .accessibilityLabel(step.isDone ? "Mark \(step.title) not done" : "Check off \(step.title)")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Nothing planned today: the one thing to do is share a reel.
private struct NextStepEmpty: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            WidgetLabel("Quiblee")
            Spacer(minLength: 0)
            Text("Share a reel to Quiblee")
                .font(.system(.headline, design: .default, weight: .bold))
                .foregroundStyle(QColor.textPrimary)
                .lineLimit(3)
                .minimumScaleFactor(0.75)
            Text("Its plan shows up here.")
                .font(.system(.caption, design: .default, weight: .medium))
                .foregroundStyle(QColor.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
