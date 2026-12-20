import SwiftUI
import QuibleeCore

/// A real countdown for one step.
///
/// In plain logic:
/// - Start sets an end date; the time left is always "end date minus now", so it stays right
///   while the app is in the background or the phone is locked.
/// - Pause keeps the seconds left; Resume sets a new end date from them.
/// - Each full minute that passes gives a gentle tick; at zero it says "Time is up".
@MainActor
struct FocusTimerCard: View {
    private let minutes: Int
    @Binding private var isUp: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var endDate: Date?
    @State private var pausedLeft: TimeInterval?
    @State private var now = Date()
    @State private var lastMinute = 0

    private static let tick: UInt64 = 250_000_000

    init(minutes: Int, isUp: Binding<Bool>) {
        self.minutes = max(minutes, 1)
        self._isUp = isUp
    }

    private var total: TimeInterval { TimeInterval(minutes * 60) }
    private var isRunning: Bool { endDate != nil }

    private var left: TimeInterval {
        if let endDate { return max(0, endDate.timeIntervalSince(now)) }
        return pausedLeft ?? total
    }

    var body: some View {
        FocusInsetCard {
            VStack(spacing: QSpace.m) {
                Text(Self.clock(left))
                    .font(.system(size: 52, weight: .black, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(QColor.textPrimary)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(QMotion.reduced(QMotion.snap, reduceMotion: reduceMotion), value: Int(left.rounded(.up)))
                    .qPulse(active: isRunning, scale: 1.03)
                    .accessibilityLabel("Time left")
                    .accessibilityValue(Self.spoken(left))
                QProgressBar(value: 1 - left / total, tint: QColor.blue, height: 10)
                timerButton
            }
            .frame(maxWidth: .infinity)
        }
        .task(id: endDate) { await run() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { now = Date() }
        }
    }

    private var timerButton: some View {
        Button(action: toggle) {
            Text(buttonTitle)
                .qText(.bodyStrong, color: isUp ? QColor.textSecondary : QColor.ink)
                .padding(.horizontal, QSpace.l)
                .frame(minWidth: 150, minHeight: 44)
                .background(Capsule(style: .continuous).fill(isUp ? QGradient.card : QGradient.blue))
                .contentShape(Capsule())
        }
        .buttonStyle(QPressableStyle(haptic: nil, pressedScale: 0.94))
        .disabled(isUp)
        .qSquash(trigger: isRunning, intensity: 0.5)
        .accessibilityLabel(buttonTitle)
    }

    private var buttonTitle: String {
        if isUp { return "Time is up" }
        if isRunning { return "Pause" }
        return left < total ? "Resume" : "Start \(minutes) min"
    }

    private func toggle() {
        guard !isUp else { return }
        QHaptics.shared.play(.navigate)
        now = Date()
        if let endDate {
            pausedLeft = max(0, endDate.timeIntervalSince(now))
            self.endDate = nil
        } else {
            QHaptics.shared.prepare(.timerMinute)
            lastMinute = Int((left / 60).rounded(.up))
            endDate = now.addingTimeInterval(left)
        }
    }

    /// Ticks while running: refreshes the clock, marks each minute, stops at zero.
    private func run() async {
        guard endDate != nil else { return }
        while !Task.isCancelled, let endDate {
            now = Date()
            let remaining = max(0, endDate.timeIntervalSince(now))
            let minute = Int((remaining / 60).rounded(.up))
            if minute < lastMinute {
                lastMinute = minute
                QHaptics.shared.play(.timerMinute)
            }
            if remaining <= 0 {
                finish()
                return
            }
            do {
                try await Task.sleep(nanoseconds: Self.tick)
            } catch {
                return
            }
        }
    }

    private func finish() {
        endDate = nil
        pausedLeft = 0
        qWithAnimation(QMotion.bouncy, reduceMotion: reduceMotion) { isUp = true }
    }

    private static func clock(_ seconds: TimeInterval) -> String {
        let whole = Int(seconds.rounded(.up))
        return String(format: "%d:%02d", whole / 60, whole % 60)
    }

    private static func spoken(_ seconds: TimeInterval) -> String {
        let whole = Int(seconds.rounded(.up))
        let minutes = whole / 60
        let rest = whole % 60
        return minutes > 0 ? "\(minutes) minutes \(rest) seconds" : "\(rest) seconds"
    }
}
