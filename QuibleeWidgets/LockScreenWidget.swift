import SwiftUI
import WidgetKit

/// Lock Screen widgets: the next step with the run of days, today's progress as a ring,
/// and a one-line "Next:" above the clock. Step text is marked private, so the system
/// redacts it whenever it hides private widget data on a locked phone.
struct LockScreenStepWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "app.quiblee.lock-step", provider: QuibleeTimelineProvider()) { entry in
            LockScreenStepView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("Next step on the Lock Screen")
        .description("Your next step, your run of days and today's progress.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct LockScreenStepView: View {
    @Environment(\.widgetFamily) private var family
    let entry: QuibleeEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            LockCircular(entry: entry)
        case .accessoryRectangular:
            LockRectangular(entry: entry)
        default:
            LockInline(entry: entry)
        }
    }
}

/// The next step, two lines at most, and "day N" when a run is going.
private struct LockRectangular: View {
    let entry: QuibleeEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Text(heading)
                    .font(.system(.caption, design: .default, weight: .heavy))
                    .lineLimit(1)
                Spacer(minLength: 4)
                if entry.streakDays > 0 {
                    Text("day \(entry.streakDays)")
                        .font(.system(.caption, design: .monospaced, weight: .bold))
                        .lineLimit(1)
                }
            }
            .minimumScaleFactor(0.8)
            Text(stepText)
                .font(.system(.footnote, design: .default, weight: .medium))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .privacySensitive()
                .invalidatableContent()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var heading: String {
        if entry.isEmpty { return "Quiblee" }
        return entry.isAllDone ? "All done" : "Next step"
    }

    private var stepText: String {
        if let next = entry.next { return next.title }
        return entry.isEmpty ? "Share a reel to Quiblee" : "\(entry.done) of \(entry.planned) done today"
    }
}

/// A ring that fills as today's steps are done, with the count inside.
private struct LockCircular: View {
    let entry: QuibleeEntry

    var body: some View {
        Gauge(value: entry.progress) {
            Text("Today")
        } currentValueLabel: {
            Text("\(entry.done)/\(entry.planned)")
                .font(.system(.caption, design: .rounded, weight: .bold))
                .minimumScaleFactor(0.6)
                .invalidatableContent()
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .accessibilityLabel("\(entry.done) of \(entry.planned) steps done today")
    }
}

/// One line above the clock.
private struct LockInline: View {
    let entry: QuibleeEntry

    var body: some View {
        Text(line)
            .privacySensitive()
            .invalidatableContent()
    }

    private var line: String {
        if let next = entry.next { return "Next: \(next.title)" }
        return entry.isEmpty ? "Share a reel to Quiblee" : "All done today"
    }
}
