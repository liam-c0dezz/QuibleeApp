import SwiftUI
import QuibleeCore

/// Lookups and small pieces shared by the focus, step-done and plan-ready sheets, and by the map.
///
/// In plain logic:
/// - A step is found by id across every plan; its reel and area come with it.
/// - A one-off step counts as done once it has been done on any day; a habit counts as done
///   when it is done today.
/// - The "why" line of a step comes from its place in the plan (the plan step has no reason
///   field of its own).
@MainActor
struct FocusStepContext {
    let step: PlanStep
    let index: Int
    let plan: Plan
    let reel: Reel?
    let areaTitle: String?

    var count: Int { plan.steps.count }
    var orderedSteps: [PlanStep] { plan.steps.sorted { $0.sort < $1.sort } }

    /// "Step 2 of 5 · Body", or "Habit · Body".
    var kicker: String {
        let place = step.isHabit ? "Habit" : "Step \(index + 1) of \(count)"
        guard let areaTitle else { return place }
        return "\(place) \u{00B7} \(areaTitle)"
    }

    var why: String { FocusWhy.line(at: index) }

    static func find(stepId: UUID, in app: AppState) -> FocusStepContext? {
        for plan in app.snapshot.plans {
            let ordered = plan.steps.sorted { $0.sort < $1.sort }
            guard let index = ordered.firstIndex(where: { $0.id == stepId }) else { continue }
            let reel = app.reel(id: plan.reelId)
            return FocusStepContext(
                step: ordered[index], index: index, plan: plan, reel: reel,
                areaTitle: app.area(id: reel?.areaId)?.title
            )
        }
        return nil
    }
}

/// Done-ness of steps and plans, the same way on the map and in the sheets.
@MainActor
enum FocusProgress {
    static func isDone(_ step: PlanStep, in app: AppState) -> Bool {
        if step.isHabit { return app.isDone(step) }
        return app.isDone(step) || !app.doneDays(for: step).isEmpty
    }

    static func doneCount(_ plan: Plan, in app: AppState) -> Int {
        plan.steps.filter { isDone($0, in: app) }.count
    }

    static func isFinished(_ plan: Plan, in app: AppState) -> Bool {
        !plan.steps.isEmpty && doneCount(plan, in: app) == plan.steps.count
    }

    /// The first step of the plan, in order, that is not done yet.
    static func nextStep(_ plan: Plan, in app: AppState) -> PlanStep? {
        plan.steps.sorted { $0.sort < $1.sort }.first { !isDone($0, in: app) }
    }
}

/// One line per place in a plan, saying why that step is there.
enum FocusWhy {
    static let lines = [
        "Setting things out removes the first excuse.",
        "Two minutes is small enough for a bad day.",
        "A little longer, while the last one is fresh.",
        "Once all the way through, so you know you can.",
        "Repeating it is what turns a reel into a habit."
    ]

    static func line(at index: Int) -> String {
        lines[min(max(index, 0), lines.count - 1)]
    }
}

/// What "See my progress" does. The map sets it; without it the button just closes the sheet.
private struct FocusOpenProgressKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    var focusOpenProgress: (() -> Void)? {
        get { self[FocusOpenProgressKey.self] }
        set { self[FocusOpenProgressKey.self] = newValue }
    }
}

/// Progress pips: one per step, the done ones filling in one after another.
struct FocusPips: View {
    let total: Int
    let done: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    private static let height: CGFloat = 8

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<max(total, 0), id: \.self) { index in
                let isOn = index < done
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous).fill(QColor.slabRaised)
                    Capsule(style: .continuous)
                        .fill(QGradient.bright)
                        .scaleEffect(x: isOn && (shown || reduceMotion) ? 1 : 0.2, y: 1, anchor: .leading)
                        .opacity(isOn && (shown || reduceMotion) ? 1 : 0)
                        .animation(
                            QMotion.reduced(QMotion.bouncy.delay(0.2 + Double(index) * 0.08), reduceMotion: reduceMotion),
                            value: shown
                        )
                }
                .frame(height: Self.height)
            }
        }
        .onAppear { shown = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(done) of \(total) steps done")
    }
}

/// The small rounded card used inside the sheets for "First step", "Next" and the timer.
struct FocusInsetCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(QSpace.plinthCompact)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(LinearGradient(
                        colors: [QColor.ground, QColor.groundDeep], startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
            }
    }
}

/// A small gray pill action ("Make it smaller", "Not today", "Reel").
struct FocusSmallAction: View {
    let title: String
    var icon: QIcon?
    let haptic: QHaptic?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: QSpace.xs) {
                if let icon {
                    QIconView(icon, size: 14)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .qText(.bodyStrong, color: QColor.textPrimary)
            .padding(.horizontal, QSpace.s)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Capsule(style: .continuous).fill(QGradient.card))
            .contentShape(Capsule())
        }
        .buttonStyle(QPressableStyle(haptic: haptic, pressedScale: 0.94))
        .accessibilityLabel(title)
    }
}
