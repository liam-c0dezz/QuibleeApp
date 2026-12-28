import SwiftUI
import QuibleeCore

/// Explains the three widgets, each with a still sample made from the person's real day.
/// The samples are plain cards, not live widgets, and nothing on them can be tapped. They
/// look like the widgets: a sky (rain tone while a step is due, clear otherwise), one frosted
/// panel, ink text, sun yellow for done. The Lock Screen samples sit on a night sky with
/// white text, as they would over a dark wallpaper. The wording follows docs/WIDGETS.md.
/// No mascot.
@MainActor
struct WidgetsGalleryView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    private static let sky = QSky.clear
    private static let intro = "Three pieces of your day for the Home Screen and Lock Screen. "
        + "The samples below use your real steps for today."
    private static let howTo = "On iPhone these are WidgetKit widgets. The check buttons work straight from the "
        + "Home Screen. To add one, touch and hold the Home Screen, tap Edit, then Add Widget, and search for Quiblee."

    private var agenda: [AgendaItem] { app.agenda }
    private var next: AgendaItem? { agenda.first { !$0.isDone } }
    private var doneCount: Int { agenda.filter(\.isDone).count }
    private var countLine: String { "\(doneCount)/\(agenda.count)" }
    private var emptyLine: String { agenda.isEmpty ? "Share a reel to Quiblee" : "Nothing left for today" }
    /// The sky a widget would show now: rain while a step is due, clear otherwise.
    private var widgetSky: QSky { next == nil ? .clear : .rain }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: QSpace.l) {
                HStack {
                    Text("Widgets")
                        .qText(.title, color: Self.sky.onSky)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    QCircleButton(.xMark, label: "Close") { dismiss() }
                }
                Text(Self.intro)
                    .qText(.body, color: QColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .qAppear(index: 1)
                caption("Next step", size: "Small", why: "One step and one button, so you can finish it without opening the app.")
                    .qAppear(index: 2)
                wall { smallSample }
                    .qAppear(index: 3)
                caption("Today\u{2019}s chain", size: "Medium",
                        why: "Your most important plan as a short chain of steps you can check off.")
                    .qAppear(index: 4)
                wall { WidgetChainSample(item: next ?? agenda.last, countLine: "\(countLine) today", sky: widgetSky) }
                    .qAppear(index: 5)
                caption("Lock Screen", size: "Rectangular, circular, inline",
                        why: "Glanceable only: the next step, your day count and today\u{2019}s progress.")
                    .qAppear(index: 6)
                wall(fill: AnyShapeStyle(QSky.night.gradient)) { lockSamples }
                    .qAppear(index: 7)
                Text(Self.howTo)
                    .qText(.caption, color: QColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, QSpace.margin)
            .padding(.top, QSpace.l)
            .padding(.bottom, QSpace.xxl)
        }
        .scrollIndicators(.hidden)
        .qSky(Self.sky, clouds: 3)
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(QRadius.card)
        .presentationBackground(Self.sky.gradient)
    }

    private func caption(_ name: String, size: String, why: String) -> some View {
        VStack(alignment: .leading, spacing: QSpace.xs) {
            HStack(alignment: .firstTextBaseline, spacing: QSpace.s) {
                Text(name).qText(.headline, color: QColor.textPrimary)
                Text(size).qText(.label, color: QColor.textSecondary)
            }
            Text(why)
                .qText(.caption, color: QColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// A backdrop standing in for the Home Screen (frosted white) or Lock Screen behind a sample.
    private func wall<Content: View>(
        fill: AnyShapeStyle = AnyShapeStyle(QGradient.card), @ViewBuilder _ content: () -> Content
    ) -> some View {
        content()
            .padding(18)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(fill))
            .accessibilityElement(children: .combine)
    }

    // MARK: Samples

    private var smallSample: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(next.flatMap { app.reel(id: $0.reelId)?.subject } ?? "Quiblee")
                .qText(.label, color: QColor.textSecondary)
                .lineLimit(1)
            Text(next?.step.title ?? emptyLine)
                .qText(.bodyStrong, color: QColor.textPrimary)
                .lineLimit(3)
            Spacer(minLength: 0)
            HStack {
                Text(next.map { "\($0.step.durationMinutes) min" } ?? "")
                    .qText(.label, color: QColor.textSecondary)
                Spacer()
                if next != nil {
                    QIconView(.check, size: 18)
                        .foregroundStyle(QColor.ink)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(QGradient.blue))
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(QGradient.card))
        .padding(8)
        .frame(width: 158, height: 158)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(widgetSky.gradient))
    }

    private var lockSamples: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(app.weekProgress.streak > 0 ? "Next step \u{00B7} day \(app.weekProgress.streak)" : "Next step")
                    .qText(.label, color: QColor.white)
                Text(next?.step.title ?? emptyLine)
                    .qText(.caption, color: QColor.white)
                    .lineLimit(2)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(QColor.white.opacity(0.14)))
            Text(countLine)
                .qText(.mono, color: QColor.white)
                .frame(width: 64, height: 64)
                .background(Circle().fill(QColor.white.opacity(0.14)))
        }
    }
}

/// The medium sample: the reel node, then up to three of its steps, joined by short connectors.
/// Finished steps are pale yellow, the current one sky blue, later ones pale blue. Text is ink.
private struct WidgetChainSample: View {
    let item: AgendaItem?
    let countLine: String
    let sky: QSky

    @Environment(AppState.self) private var app

    private static let shown = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(reelName).qText(.label, color: QColor.textSecondary).lineLimit(1)
                Spacer()
                Text(countLine).qText(.label, color: QColor.textPrimary)
            }
            if let item {
                HStack(spacing: 5) {
                    node(label: "Reel", text: reelName, fill: AnyShapeStyle(QGradient.tile(0)), isCurrent: false)
                    ForEach(window(for: item), id: \.step.id) { entry in
                        Capsule().fill(QColor.groundDeep).frame(width: 8, height: 3)
                        node(label: entry.label, text: entry.step.title, fill: entry.fill, isCurrent: entry.isCurrent)
                    }
                }
            } else {
                Text("Your first plan shows up here as a chain.")
                    .qText(.caption, color: QColor.textSecondary)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 142, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(QGradient.card))
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(sky.gradient))
    }

    private var reelName: String {
        item.flatMap { app.reel(id: $0.reelId)?.subject } ?? "Quiblee"
    }

    private struct Entry {
        let step: PlanStep
        let label: String
        let fill: AnyShapeStyle
        let isCurrent: Bool
    }

    /// The current step with at most one step before it.
    private func window(for item: AgendaItem) -> [Entry] {
        guard let plan = app.plan(forReel: item.reelId) else { return [] }
        let steps = plan.steps.sorted { $0.sort < $1.sort }
        let current = steps.firstIndex { $0.id == item.step.id } ?? 0
        let start = max(0, min(current - 1, steps.count - Self.shown))
        return steps.indices.filter { $0 >= start && $0 < start + Self.shown }.map { index in
            let step = steps[index]
            let done = step.isHabit ? app.isDone(step) : !app.doneDays(for: step).isEmpty
            let fill: AnyShapeStyle = done
                ? AnyShapeStyle(QColor.brightLight.opacity(0.5))
                : (index == current ? AnyShapeStyle(QGradient.blue) : AnyShapeStyle(QColor.slabRaised))
            return Entry(
                step: step, label: step.isHabit ? "Habit" : "Step \(index + 1)",
                fill: fill, isCurrent: !done && index == current
            )
        }
    }

    private func node(label: String, text: String, fill: AnyShapeStyle, isCurrent: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).qText(.label, color: QColor.textSecondary)
            Text(text)
                .qText(.caption, color: isCurrent ? QColor.textPrimary : QColor.textSecondary)
                .lineLimit(3)
                .minimumScaleFactor(0.8)
        }
        .padding(8)
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(fill))
    }
}
