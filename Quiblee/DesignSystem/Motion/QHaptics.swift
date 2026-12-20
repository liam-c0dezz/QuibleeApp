import CoreHaptics
import SwiftUI
import UIKit

/// Every haptic the app can fire. When to use each one is in docs/HAPTICS.md.
///
/// Prefer the named moments (`navigate`, `select`, `reelLanded`, ...). The plain feels
/// (`tap`, `soft`, `rigid`, `heavy`, `success`, `error`) and the older names stay for
/// existing callers.
public enum QHaptic: String, CaseIterable {
    // Plain feels.
    case tap, soft, rigid, heavy, select, success, warning, error
    // Older named moments.
    case reelSaved, stepDone, planReady, streakKept, slabDrop, quizTick
    // Named moments.
    /// Light tap: moving between screens, opening or closing something.
    case navigate
    /// Soft thud: a reel lands on the map as a new node.
    case reelLanded
    /// Bigger celebration: a whole plan or a whole day is finished.
    case celebrate
    /// Gentle tick: each minute of the focus timer.
    case timerMinute
    /// Rigid tap: a node on the map is picked up.
    case nodePickUp
    /// Rigid tap, a little firmer: a node on the map is dropped in place.
    case nodeDrop

    /// Played as a Core Haptics pattern when the device supports it.
    var isCustomPattern: Bool {
        switch self {
        case .reelSaved, .reelLanded, .stepDone, .planReady, .streakKept, .celebrate, .slabDrop, .quizTick:
            return true
        default:
            return false
        }
    }

    /// Small ticks that may fire in quick runs (a slider, a timer). Only these are throttled,
    /// so a celebration right after a check still plays.
    var isThrottled: Bool {
        switch self {
        case .tap, .navigate, .select, .quizTick, .timerMinute, .soft:
            return true
        default:
            return false
        }
    }
}

/// Plays UIKit feedback through prepared generators, and Core Haptics patterns for the
/// bigger moments. Silent when the person turns haptics off in Settings.
@MainActor
public final class QHaptics {
    public static let shared = QHaptics()

    /// The `UserDefaults` key Settings writes the on/off choice to.
    public static let settingKey = "haptics.on"

    /// Turn off from settings. Haptics also stay silent on unsupported hardware.
    public var isEnabled = true

    private let minimumInterval: TimeInterval = 0.08
    private var lastTick: Date = .distantPast
    private var engine: CHHapticEngine?
    private let supportsCoreHaptics: Bool

    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let softImpact = UIImpactFeedbackGenerator(style: .soft)
    private let rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let selection = UISelectionFeedbackGenerator()
    private let notification = UINotificationFeedbackGenerator()

    private init() {
        if UserDefaults.standard.object(forKey: Self.settingKey) != nil {
            isEnabled = UserDefaults.standard.bool(forKey: Self.settingKey)
        }
        supportsCoreHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
        prepareEngine()
    }

    public func play(_ haptic: QHaptic) {
        guard isEnabled else { return }
        if haptic.isThrottled {
            let now = Date()
            guard now.timeIntervalSince(lastTick) >= minimumInterval else { return }
            lastTick = now
        }
        if haptic.isCustomPattern, playPattern(for: haptic) {
            return
        }
        playFallback(haptic)
    }

    /// Wakes the generator for `haptic` so it fires without delay. Call it just before a
    /// moment you can see coming, such as when a drag starts or a timer is about to tick.
    public func prepare(_ haptic: QHaptic) {
        guard isEnabled else { return }
        switch haptic {
        case .tap, .navigate, .quizTick, .timerMinute: lightImpact.prepare()
        case .soft, .reelLanded, .reelSaved: softImpact.prepare()
        case .rigid, .nodePickUp, .nodeDrop: rigidImpact.prepare()
        case .heavy, .slabDrop: heavyImpact.prepare()
        case .select: selection.prepare()
        case .success, .warning, .error, .stepDone, .planReady, .streakKept, .celebrate: notification.prepare()
        }
    }

    // MARK: UIKit generators

    private func playFallback(_ haptic: QHaptic) {
        switch haptic {
        case .tap, .navigate, .quizTick: impact(lightImpact)
        case .timerMinute: impact(lightImpact, intensity: 0.5)
        case .soft, .reelLanded, .reelSaved: impact(softImpact)
        case .rigid, .nodePickUp: impact(rigidImpact, intensity: 0.8)
        case .nodeDrop: impact(rigidImpact)
        case .heavy, .slabDrop: impact(heavyImpact)
        case .select:
            selection.selectionChanged()
            selection.prepare()
        case .success, .stepDone, .planReady, .streakKept, .celebrate: notify(.success)
        case .warning: notify(.warning)
        case .error: notify(.error)
        }
    }

    private func impact(_ generator: UIImpactFeedbackGenerator, intensity: CGFloat = 1) {
        generator.impactOccurred(intensity: intensity)
        generator.prepare()
    }

    private func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        notification.notificationOccurred(type)
        notification.prepare()
    }

    // MARK: Core Haptics

    private func prepareEngine() {
        guard supportsCoreHaptics else { return }
        do {
            let newEngine = try CHHapticEngine()
            newEngine.isAutoShutdownEnabled = true
            newEngine.resetHandler = { [weak self] in
                Task { @MainActor in self?.restartEngine() }
            }
            newEngine.stoppedHandler = { _ in }
            try newEngine.start()
            engine = newEngine
        } catch {
            engine = nil
        }
    }

    private func restartEngine() {
        do {
            try engine?.start()
        } catch {
            engine = nil
        }
    }

    /// Returns false when the pattern could not be played, so the caller falls back.
    private func playPattern(for haptic: QHaptic) -> Bool {
        guard supportsCoreHaptics else { return false }
        if engine == nil { prepareEngine() }
        guard let engine else { return false }
        do {
            let pattern = try CHHapticPattern(events: QHapticPatterns.events(for: haptic), parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try engine.start()
            try player.start(atTime: CHHapticTimeImmediate)
            return true
        } catch {
            return false
        }
    }
}

private struct QHapticTriggerModifier<Trigger: Equatable>: ViewModifier {
    let haptic: QHaptic
    let trigger: Trigger

    func body(content: Content) -> some View {
        content.onChange(of: trigger) { _, _ in
            QHaptics.shared.play(haptic)
        }
    }
}

public extension View {
    /// Plays `haptic` every time `trigger` changes.
    func qHaptic<Trigger: Equatable>(_ haptic: QHaptic, trigger: Trigger) -> some View {
        modifier(QHapticTriggerModifier(haptic: haptic, trigger: trigger))
    }
}
