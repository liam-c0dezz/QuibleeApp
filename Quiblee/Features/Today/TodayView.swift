import SwiftUI
import QuibleeCore

/// Drift: today's drops (the steps due today) floating on the sky. No mascot.
///
/// In plain logic:
/// - Header: the date, "Today, drifting.", how many drops are done ("2/5") and a filling bar.
/// - Collapsed (`isExpanded` false, for a peeking drawer): only the header and what is next.
/// - Expanded: every drop as a frosted card that bobs and can be dragged and flung, plus
///   "Send a gust" to push them all. With Reduce Motion the drops are a plain list instead.
/// - On a card: the round check marks the drop done (`.stepDone`; the check that clears the
///   whole day plays `.celebrate`), a tap on the card opens the drop with its timer, and the
///   arrow opens the reel it came from. In the plain list a tap on the row is the check.
/// - The sky is rain while drops are due and clear otherwise. Pass `onClose` for a close button.
@MainActor
struct TodayView: View {
    private let isExpanded: Bool
    private let onClose: (() -> Void)?

    init(isExpanded: Bool, onClose: (() -> Void)? = nil) {
        self.isExpanded = isExpanded
        self.onClose = onClose
    }

    private struct Target: Identifiable {
        let id: UUID
    }

    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var openReel: Target?
    @State private var openStep: Target?
    @State private var dayFinished = 0
    @State private var gusts = 0

    private var agenda: [AgendaItem] { app.agenda }
    private var doneCount: Int { agenda.filter(\.isDone).count }
    private var allDone: Bool { !agenda.isEmpty && doneCount == agenda.count }
    private var progress: Double {
        agenda.isEmpty ? 0 : Double(doneCount) / Double(agenda.count)
    }
    private var sky: QSky { doneCount < agenda.count ? .rain : .clear }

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
                drops
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                footer
            }
        }
        .padding(.horizontal, QSpace.margin)
        .padding(.top, QSpace.m)
        .qSky(sky, clouds: 3)
        .qAnimation(QMotion.heavy, value: isExpanded, reduceMotion: reduceMotion)
        .qAnimation(QMotion.spring, value: doneCount, reduceMotion: reduceMotion)
        .sheet(item: $openReel) { target in
            ReelDetailView(reelId: target.id, onOpenDay: { openReel = nil })
        }
        .sheet(item: $openStep) { target in
            StepFocusSheet(stepId: target.id)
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
                .qText(.label, color: sky.onSky.opacity(0.8))
        }
        .frame(minHeight: 44)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: QSpace.m) {
            HStack(alignment: .lastTextBaseline, spacing: QSpace.m) {
                Text(allDone ? "Cleared." : "Today, drifting.")
                    .qText(.title, color: sky.onSky)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .qSlideSwap(allDone, from: .bottom)
                Spacer(minLength: QSpace.s)
                QNumberTicker(doneCount, style: .title, color: sky.onSky, suffix: "/\(agenda.count)", haptic: false)
                    .qJelly(trigger: dayFinished)
            }
            QProgressBar(value: progress, tint: QColor.bright, height: 10)
            if !isExpanded, let next = agenda.first(where: { !$0.isDone }) {
                Text("Next drop: \(next.step.title)")
                    .qText(.caption, color: sky.onSky.opacity(0.8))
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(allDone ? "Today, sky cleared" : "Today, drifting")
        .accessibilityValue("\(doneCount) of \(agenda.count) drops done")
    }

    // MARK: Drops

    @ViewBuilder
    private var drops: some View {
        if agenda.isEmpty {
            DriftEmptyState()
                .frame(maxHeight: .infinity, alignment: .top)
        } else if reduceMotion {
            stillList
        } else {
            DriftField(
                items: agenda, gusts: gusts, caption: caption,
                onCheck: check,
                onOpenStep: { item in
                    QHaptics.shared.play(.navigate)
                    openStep = Target(id: item.step.id)
                },
                onOpenReel: { item in openReel = Target(id: item.reelId) }
            )
        }
    }

    /// Reduce Motion: the same drops as a plain list that does not move.
    private var stillList: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(Array(agenda.enumerated()), id: \.element.id) { index, item in
                    PlanStepCard(
                        title: item.step.title, caption: caption(item), isDone: item.isDone, index: index,
                        onTap: { check(item) },
                        onOpen: { openReel = Target(id: item.reelId) }
                    )
                }
            }
            .padding(.vertical, QSpace.xs)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: QSpace.s) {
            if !agenda.isEmpty && !reduceMotion {
                QPillButton("Send a gust", icon: .arrowPath, style: .secondary, haptic: .soft) { gusts += 1 }
                    .accessibilityHint("Pushes the floating drops around")
            }
            if postponedCount > 0 {
                Text(postponedCount == 1 ? "1 drop moved to tomorrow" : "\(postponedCount) drops moved to tomorrow")
                    .qText(.caption, color: sky.onSky.opacity(0.75))
                    .transition(.opacity)
            }
            Text(line)
                .qText(.body, color: sky.onSky.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
                .qSlideSwap(line, from: .bottom)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, QSpace.m)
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

    // MARK: Status line

    private var line: String {
        if agenda.isEmpty { return "Clear sky today." }
        if allDone { return "Every drop done. The sky is clear." }
        return doneCount > 0 ? "\(doneCount) down. The sky is thinning." : "Start with the smallest drop."
    }
}

/// Nothing is due today: a picture and one plain sentence on a card.
private struct DriftEmptyState: View {
    var body: some View {
        VStack(spacing: QSpace.m) {
            QArtView(.umbrella, size: 120)
            Text("Nothing is drifting yet. Make a cloud rain and today's drop floats here.")
                .qText(.body, color: QColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(QSpace.plinth)
        .frame(maxWidth: .infinity)
        .qSlabBackground(.slab)
    }
}
