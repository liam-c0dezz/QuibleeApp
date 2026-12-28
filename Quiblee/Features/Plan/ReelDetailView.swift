import SwiftUI
import QuibleeCore

/// The plan screen for one reel (one cloud), opened from the sky map or from Drift. No mascot.
///
/// In plain logic:
/// - Header: back, the area and importance (or "Holding" when there is no plan), the cloud
///   picture (dimmed while it is holding) and the reel's name.
/// - With a plan: the steps as cards. Tapping a step opens its focus sheet (timer, "Make it
///   smaller", "Not today", done). Below them the "Keep it as a habit" switch for the step that
///   repeats, one line about progress, and "See it drift today".
/// - Without a plan: holding. "This cloud is holding. It has no plan yet." and
///   "Make it rain", which opens the questions when a pass allows a plan, or the paywall
///   when it does not.
/// - Always: open the original reel, or archive it.
@MainActor
struct ReelDetailView: View {
    private let reelId: UUID
    private let onOpenDay: (() -> Void)?

    /// `onOpenDay` replaces what "See it drift today" does. Without it, today opens in a sheet.
    init(reelId: UUID, onOpenDay: (() -> Void)? = nil) {
        self.reelId = reelId
        self.onOpenDay = onOpenDay
    }

    private struct FocusTarget: Identifiable {
        let id: UUID
    }

    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var confirmArchive = false
    @State private var showDay = false
    @State private var focus: FocusTarget?
    @State private var showProgress = false

    private static let cloudWidth: CGFloat = 96
    private static let sheetHandOff: UInt64 = 350_000_000

    var body: some View {
        Group {
            if let reel = app.reel(id: reelId) {
                content(reel)
            } else {
                gone
            }
        }
        .qSky(.clear, clouds: 3)
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(QRadius.card)
        .presentationBackground(QGradient.ground)
    }

    private func content(_ reel: Reel) -> some View {
        let plan = app.plan(forReel: reel.id)
        return VStack(spacing: QSpace.m) {
            ScrollView {
                VStack(alignment: .leading, spacing: QSpace.l) {
                    topRow(reel, hasPlan: plan != nil)
                    titleRow(title: plan?.title ?? reel.subject, isHolding: plan == nil)
                    if let plan {
                        planned(plan)
                    } else {
                        locked
                    }
                    quietActions(reel)
                }
                .padding(.horizontal, QSpace.margin)
                .padding(.top, QSpace.l)
                .padding(.bottom, QSpace.m)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            mainButton(reel, hasPlan: plan != nil)
                .padding(.horizontal, QSpace.margin)
                .padding(.bottom, QSpace.m)
        }
        .confirmationDialog("Archive this reel?", isPresented: $confirmArchive, titleVisibility: .visible) {
            Button("Archive", role: .destructive) {
                app.archive(reelId: reel.id)
                QHaptics.shared.play(.warning)
                dismiss()
            }
            Button("Keep it", role: .cancel) {}
        } message: {
            Text("It leaves your sky. Its days stay counted.")
        }
        .sheet(item: $focus) { target in
            StepFocusSheet(stepId: target.id)
                .environment(\.focusOpenProgress, openProgressLater)
        }
        .sheet(isPresented: $showProgress) { ProgressScreen() }
        .sheet(isPresented: $showDay) {
            TodayView(isExpanded: true, onClose: { showDay = false })
                .presentationDragIndicator(.hidden)
                .presentationCornerRadius(QRadius.card)
                .presentationBackground(QGradient.ground)
        }
    }

    // MARK: Header

    private func topRow(_ reel: Reel, hasPlan: Bool) -> some View {
        HStack(spacing: QSpace.m) {
            ScreenCircleButton(icon: .chevronLeft, label: "Back") { dismiss() }
            Spacer(minLength: QSpace.s)
            Text(hasPlan ? kicker(reel) : "Holding")
                .qText(.label, color: QColor.textSecondary)
                .multilineTextAlignment(.trailing)
        }
        .qAppear(index: 0)
    }

    /// "Body · importance 72": the area and how much the reel matters.
    private func kicker(_ reel: Reel) -> String {
        let area = app.area(id: reel.areaId)?.title
        let importance = reel.importance.map { "importance \($0)" }
        let parts = [area, importance].compactMap { $0 }
        return parts.isEmpty ? reel.platform.displayName : parts.joined(separator: " \u{00B7} ")
    }

    /// The cloud picture and the reel's name. The cloud is dimmed while it holds no plan.
    private func titleRow(title: String, isHolding: Bool) -> some View {
        HStack(alignment: .center, spacing: 16) {
            Image("QuibCloud")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: Self.cloudWidth)
                .grayscale(isHolding ? 0.5 : 0)
                .opacity(isHolding ? 0.7 : 1)
                .shadow(color: QColor.ink.opacity(0.18), radius: 8, x: 0, y: 6)
                .accessibilityHidden(true)
            Text(title)
                .qText(.title, color: QColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .qAppear(index: 1)
    }

    // MARK: Planned

    @ViewBuilder
    private func planned(_ plan: Plan) -> some View {
        let steps = plan.steps.sorted { $0.sort < $1.sort }
        let doneCount = steps.filter(isFinished).count
        VStack(spacing: 10) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                PlanStepCard(
                    title: step.title, caption: step.whenLine, isDone: isFinished(step),
                    index: index + 2, opensStep: true
                ) {
                    QHaptics.shared.play(.navigate)
                    focus = FocusTarget(id: step.id)
                }
            }
        }
        if let habitStep = steps.last(where: { $0.isHabit }) ?? steps.last {
            habitCard(habitStep)
        }
        Text(planLine(done: doneCount, of: steps.count))
            .qText(.body, color: QColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .qSlideSwap(doneCount, from: .bottom)
    }

    /// A one-off step counts as done once it was done on any day; a habit only when done today.
    private func isFinished(_ step: PlanStep) -> Bool {
        step.isHabit ? app.isDone(step) : !app.doneDays(for: step).isEmpty
    }

    private func planLine(done: Int, of total: Int) -> String {
        if total > 0 && done == total { return "Every drop done. This sky is clear." }
        return done > 0 ? "Nice. Keep it raining." : "Small on purpose. Tap a drop to start it."
    }

    /// The step that repeats: switch it on to keep it as a habit.
    private func habitCard(_ step: PlanStep) -> some View {
        let isOn = Binding(
            get: { step.isHabit },
            set: { on in app.setHabit(stepId: step.id, isHabit: on, frequency: step.frequency) }
        )
        return Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: QSpace.xxs) {
                Text("Keep it as a habit")
                    .qText(.bodyStrong, color: QColor.textPrimary)
                Text(step.isHabit
                     ? "\(step.title) repeats, \(step.frequency.label.lowercased())"
                     : "The last drop can repeat \(step.frequency.label.lowercased())")
                    .qText(.caption, color: QColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .qSlideSwap(step.isHabit, from: .bottom)
            }
        }
        .toggleStyle(QToggleStyle())
        .padding(QSpace.plinth)
        .qSlabBackground(.deep)
        .accessibilityLabel("Keep it as a habit")
        .qAppear(index: 7)
    }

    // MARK: No plan yet

    private var locked: some View {
        HStack(alignment: .top, spacing: QSpace.m) {
            QIconView(.lockClosed, size: 20)
                .foregroundStyle(QColor.ink)
                .accessibilityHidden(true)
            Text("This cloud is holding. It has no plan yet, so nothing rains from it.")
                .qText(.body, color: QColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(QSpace.plinth)
        .qSlabBackground(.slab)
        .accessibilityElement(children: .combine)
        .qAppear(index: 2)
    }

    // MARK: Actions

    @ViewBuilder
    private func mainButton(_ reel: Reel, hasPlan: Bool) -> some View {
        if hasPlan {
            QPillButton("See it drift today", icon: .arrowRight, haptic: .navigate) { openDay() }
        } else {
            QPillButton("Make it rain", icon: .lockClosed, style: .accent, haptic: nil) { unlock(reel) }
                .qPopIn(delay: 0.25)
        }
    }

    /// With a pass that allows a plan, the questions open (answers already given are kept).
    /// Without one, the paywall opens; the reel stays saved and locked whatever happens there.
    private func unlock(_ reel: Reel) {
        if app.canGeneratePlan {
            QHaptics.shared.play(.navigate)
            leave { app.quizReelId = reel.id }
        } else {
            QHaptics.shared.play(.warning)
            app.lastPlanLock = app.planAllowance.lockReason
            leave { app.paywallContext = .waitingReel(reelId: reel.id) }
        }
    }

    /// "See my progress" from the step-done sheet: that sheet closes first, then Progress opens.
    private func openProgressLater() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: Self.sheetHandOff)
            showProgress = true
        }
    }

    private func openDay() {
        if let onOpenDay {
            onOpenDay()
        } else {
            showDay = true
        }
    }

    /// Closes this sheet first, then runs `next`, so two sheets never present at once.
    private func leave(then next: @escaping @MainActor () -> Void) {
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: Self.sheetHandOff)
            next()
        }
    }

    private func quietActions(_ reel: Reel) -> some View {
        HStack(spacing: QSpace.l) {
            if let url = URL(string: reel.url), url.scheme == "https" {
                quietButton("Open the original reel") { openURL(url) }
                    .accessibilityHint("Opens \(reel.platform.displayName)")
            }
            quietButton("Archive") { confirmArchive = true }
        }
        .frame(maxWidth: .infinity)
    }

    private func quietButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .qText(.caption, color: QColor.textSecondary)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(QPressableStyle(haptic: .tap))
    }

    private var gone: some View {
        VStack(spacing: QSpace.l) {
            Text("This reel is not here any more.")
                .qText(.headline, color: QColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            QPillButton("Close", style: .secondary) { dismiss() }
                .qPopIn(delay: 0.2)
        }
        .padding(QSpace.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
