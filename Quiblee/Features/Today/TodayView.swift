import SwiftUI
import QuibleeCore

/// Today: the date, how much of the day is done ("2/5" and a filling bar), then every step as a
/// card to check off. No mascot.
///
/// - Collapsed (`isExpanded` false, for a peeking drawer): the count, the bar and what is next.
/// - Expanded: the whole day in time order, the steps moved to tomorrow (counted, not listed),
///   and one status line at the bottom.
/// - Checking a step plays `.stepDone`; the check that finishes the whole day plays `.celebrate`
///   instead. The arrow on a card opens that reel. Pass `onClose` to show a close button.
@MainActor
struct TodayView: View {
    private let isExpanded: Bool
    private let onClose: (() -> Void)?

    init(isExpanded: Bool, onClose: (() -> Void)? = nil) {
        self.isExpanded = isExpanded
        self.onClose = onClose
    }

    private struct OpenReel: Identifiable {
        let id: UUID
    }

    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var openReel: OpenReel?
    @State private var dayFinished = 0

    private var agenda: [AgendaItem] { app.agenda }
    private var doneCount: Int { agenda.filter(\.isDone).count }
    private var allDone: Bool { !agenda.isEmpty && doneCount == agenda.count }
    private var progress: Double {
        agenda.isEmpty ? 0 : Double(doneCount) / Double(agenda.count)
    }

    /// Steps of active plans that were moved off today with "Not today".
    private var postponedCount: Int {
        let today = app.today
        let planned = Set(app.visibleReels.filter { $0.status == .planned }.map(\.id))
        return app.snapshot.plans
            .filter { planned.contains($0.reelId) }
            .flatMap(\.steps)
            .filter { $0.isPostponed(on: today) }
            .count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: QSpace.l) {
            if isExpanded {
                topRow
            }
            header
            if isExpanded {
                steps
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                if postponedCount > 0 {
                    postponedLine
                }
                Text(line)
                    .qText(.body, color: QColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .qSlideSwap(line, from: .bottom)
                    .padding(.bottom, QSpace.m)
            }
        }
        .padding(.horizontal, QSpace.margin)
        .padding(.top, QSpace.m)
        .qAnimation(QMotion.heavy, value: isExpanded, reduceMotion: reduceMotion)
        .qAnimation(QMotion.spring, value: doneCount, reduceMotion: reduceMotion)
        .sheet(item: $openReel) { target in
            ReelDetailView(reelId: target.id, onOpenDay: { openReel = nil })
        }
    }

    // MARK: Header

    private var topRow: some View {
        HStack(spacing: QSpace.m) {
            if let onClose {
                ScreenCircleButton(icon: .chevronDown, label: "Close today", action: onClose)
            }
            Spacer(minLength: QSpace.s)
            Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                .qText(.label, color: QColor.textSecondary)
        }
        .frame(minHeight: 44)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: QSpace.m) {
            HStack(alignment: .lastTextBaseline, spacing: QSpace.m) {
                Text(allDone ? "All done." : "Today")
                    .qText(isExpanded ? .display : .title, color: QColor.textPrimary)
                    .lineLimit(1)
                    .qSlideSwap(allDone, from: .bottom)
                Spacer(minLength: QSpace.s)
                QNumberTicker(doneCount, style: .title, color: QColor.bright, suffix: "/\(agenda.count)", haptic: false)
                    .qJelly(trigger: dayFinished)
            }
            QProgressBar(value: progress, tint: QColor.bright, height: 10)
            if !isExpanded, let next = agenda.first(where: { !$0.isDone }) {
                Text("Next: \(next.step.title)")
                    .qText(.caption, color: QColor.textSecondary)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(allDone ? "Today, all done" : "Today")
        .accessibilityValue("\(doneCount) of \(agenda.count) steps done")
    }

    // MARK: Steps

    private var steps: some View {
        ScrollView {
            if agenda.isEmpty {
                Text("Nothing planned yet. Share a reel in.")
                    .qText(.body, color: QColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, QSpace.xs)
            } else {
                VStack(spacing: 10) {
                    ForEach(Array(agenda.enumerated()), id: \.element.id) { index, item in
                        PlanStepCard(
                            title: item.step.title, caption: caption(item), isDone: item.isDone, index: index,
                            onTap: { check(item) },
                            onOpen: { openReel = OpenReel(id: item.reelId) }
                        )
                    }
                }
                .padding(.vertical, QSpace.xs)
            }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
    }

    /// "Body · 7:15 · 10m": the area the step belongs to, when it starts and how long it takes.
    private func caption(_ item: AgendaItem) -> String {
        let area = app.area(id: app.reel(id: item.reelId)?.areaId)?.title ?? QColor.areaName(item.colorIndex)
        let time = item.step.startMinute.map(DayPlanner.clock) ?? item.step.anchor.title
        return [area, time, DayPlanner.durationLabel(item.step.durationMinutes)].joined(separator: " \u{00B7} ")
    }

    /// One haptic per check: `.celebrate` when it finishes the day, otherwise `.stepDone`.
    private func check(_ item: AgendaItem) {
        let nowDone = app.toggle(item.step)
        guard nowDone else {
            QHaptics.shared.play(.tap)
            return
        }
        let finishedDay = app.agenda.allSatisfy(\.isDone)
        QHaptics.shared.play(finishedDay ? .celebrate : .stepDone)
        if finishedDay { dayFinished += 1 }
    }

    /// AppState has no way yet to bring a postponed step back to today, so this only counts them.
    private var postponedLine: some View {
        Text(postponedCount == 1
             ? "1 step moved to tomorrow"
             : "\(postponedCount) steps moved to tomorrow")
            .qText(.caption, color: QColor.textMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .transition(.opacity)
    }

    // MARK: Status line

    private var line: String {
        if agenda.isEmpty { return "An empty day. Let us fix that." }
        if allDone { return "The whole day, done." }
        return doneCount > 0 ? "\(doneCount) down. Easy." : "Start with the smallest one."
    }
}
