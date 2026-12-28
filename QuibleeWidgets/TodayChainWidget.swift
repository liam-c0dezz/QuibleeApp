import SwiftUI
import WidgetKit

/// Medium widget: the most important unfinished plan, drawn as its reel node followed by up
/// to three step nodes, joined by connectors, on a frosted panel over a sky. The sky is the
/// rain tone while a step is due and clear once the day is done or empty.
struct TodayChainWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "app.quiblee.today", provider: QuibleeTimelineProvider()) { entry in
            TodayChainView(entry: entry)
                .containerBackground(for: .widget) { WidgetSky.current(for: entry).gradient }
        }
        .contentMarginsDisabled()
        .configurationDisplayName("Today's chain")
        .description("Your most important plan as a chain of steps. Check them off right here.")
        .supportedFamilies([.systemMedium])
    }
}

struct TodayChainView: View {
    let entry: QuibleeEntry

    private static let stepLimit = 3

    var body: some View {
        Group {
            if let reel = entry.focusReel {
                VStack(alignment: .leading, spacing: 8) {
                    header
                    chain(reel: reel, steps: entry.chainSteps(limit: Self.stepLimit))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                empty
            }
        }
        .widgetPanel()
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            WidgetLabel("Today's chain")
            Spacer(minLength: 8)
            Text("\(entry.done)/\(entry.planned) today")
                .font(.system(.caption, design: .monospaced, weight: .bold))
                .foregroundStyle(entry.isAllDone ? QColor.textPrimary : QColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(.numericText())
                .invalidatableContent()
                .accessibilityLabel("\(entry.done) of \(entry.planned) steps done today")
        }
    }

    private func chain(reel: WidgetReel, steps: [WidgetStep]) -> some View {
        let current = steps.first { !$0.isDone }?.id
        return HStack(spacing: 0) {
            ChainReelNode(name: reel.name)
            ForEach(steps) { step in
                WidgetConnector(isLit: step.isDone || step.id == current)
                ChainStepNode(step: step, state: state(of: step, current: current))
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func state(of step: WidgetStep, current: UUID?) -> ChainNodeState {
        if step.isDone { return .done }
        return step.id == current ? .current : .later
    }

    private var empty: some View {
        HStack(spacing: 0) {
            ChainReelNode(name: "Your next reel")
            WidgetConnector(isLit: false)
            VStack(alignment: .leading, spacing: 4) {
                Text("Share a reel to Quiblee")
                    .font(.system(.headline, design: .default, weight: .bold))
                    .foregroundStyle(QColor.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                Text("Its plan lands here as a chain of small steps.")
                    .font(.system(.caption, design: .default, weight: .medium))
                    .foregroundStyle(QColor.textSecondary)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
            }
            .padding(.leading, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

enum ChainNodeState {
    /// Finished: pale yellow with a sun-yellow check.
    case done
    /// The step to do now: sky blue.
    case current
    /// Still to come: pale blue, with a faint check.
    case later
}

/// The first node: the reel the plan came from.
private struct ChainReelNode: View {
    let name: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            QIconView(.play, size: 14)
                .foregroundStyle(QColor.ink.opacity(0.85))
            Spacer(minLength: 0)
            Text(name)
                .font(.system(.caption2, design: .default, weight: .bold))
                .foregroundStyle(QColor.ink)
                .lineLimit(3)
                .minimumScaleFactor(0.75)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(QGradient.tile(0), in: RoundedRectangle(cornerRadius: WidgetStyle.nodeRadius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reel: \(name)")
    }
}

/// A step node. Text is ink on every state. Tapping it checks the step off, or back on.
private struct ChainStepNode: View {
    let step: WidgetStep
    let state: ChainNodeState

    var body: some View {
        Button(intent: ToggleStepIntent(stepId: step.id)) {
            VStack(alignment: .leading, spacing: 4) {
                WidgetCheck(isDone: step.isDone, diameter: 18, onBlue: state == .current, isFaint: state == .later)
                Spacer(minLength: 0)
                Text(step.title)
                    .font(.system(.caption2, design: .default, weight: .semibold))
                    .foregroundStyle(state == .current ? QColor.textPrimary : QColor.textSecondary)
                    .lineLimit(3)
                    .minimumScaleFactor(0.75)
            }
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(fill, in: RoundedRectangle(cornerRadius: WidgetStyle.nodeRadius, style: .continuous))
            .invalidatableContent()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(step.isDone ? "\(step.title), done" : "Check off \(step.title)")
    }

    private var fill: AnyShapeStyle {
        switch state {
        case .done: return AnyShapeStyle(QColor.brightLight.opacity(0.5))
        case .current: return AnyShapeStyle(QGradient.blue)
        case .later: return AnyShapeStyle(QColor.slabRaised)
        }
    }
}
