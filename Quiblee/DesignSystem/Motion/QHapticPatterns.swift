import CoreHaptics

/// Core Haptics event lists for the named moments that are more than one tap.
/// Intensity and sharpness run 0...1: low sharpness feels round and dull, high feels crisp.
enum QHapticPatterns {
    static func events(for haptic: QHaptic) -> [CHHapticEvent] {
        switch haptic {
        case .reelLanded, .reelSaved:
            return softThud
        case .stepDone:
            return crispSuccess
        case .planReady:
            return risingSuccess
        case .celebrate, .streakKept:
            return celebration
        case .slabDrop:
            return [
                transient(at: 0, intensity: 1, sharpness: 0.3),
                continuous(at: 0.01, duration: 0.08, intensity: 0.5, sharpness: 0.05)
            ]
        case .quizTick:
            return [transient(at: 0, intensity: 0.4, sharpness: 0.9)]
        default:
            return [transient(at: 0, intensity: 0.5, sharpness: 0.5)]
        }
    }

    /// A round, low bump with a short tail, like something soft set down.
    private static var softThud: [CHHapticEvent] {
        [
            transient(at: 0, intensity: 0.75, sharpness: 0.15),
            continuous(at: 0.01, duration: 0.14, intensity: 0.3, sharpness: 0.05)
        ]
    }

    /// Two quick, sharp taps, the second stronger: a clean "done".
    private static var crispSuccess: [CHHapticEvent] {
        [
            transient(at: 0, intensity: 0.55, sharpness: 0.9),
            transient(at: 0.08, intensity: 0.9, sharpness: 0.75)
        ]
    }

    /// A swell that builds, then lands on one firm tap: "your plan is ready".
    private static var risingSuccess: [CHHapticEvent] {
        [
            continuous(at: 0, duration: 0.25, intensity: 0.2, sharpness: 0.2),
            continuous(at: 0.25, duration: 0.25, intensity: 0.45, sharpness: 0.35),
            continuous(at: 0.5, duration: 0.15, intensity: 0.7, sharpness: 0.45),
            transient(at: 0.68, intensity: 1, sharpness: 0.6)
        ]
    }

    /// Two strong beats, then a light shimmer: a whole plan or day finished.
    private static var celebration: [CHHapticEvent] {
        let beats = [
            transient(at: 0, intensity: 1, sharpness: 0.4),
            transient(at: 0.16, intensity: 0.85, sharpness: 0.45)
        ]
        let shimmer = (0..<6).map { step in
            transient(at: 0.4 + Double(step) * 0.05, intensity: 0.35, sharpness: 0.95)
        }
        return beats + shimmer
    }

    private static func transient(at time: TimeInterval, intensity: Float, sharpness: Float) -> CHHapticEvent {
        CHHapticEvent(
            eventType: .hapticTransient,
            parameters: parameters(intensity: intensity, sharpness: sharpness),
            relativeTime: time
        )
    }

    private static func continuous(
        at time: TimeInterval,
        duration: TimeInterval,
        intensity: Float,
        sharpness: Float
    ) -> CHHapticEvent {
        CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: parameters(intensity: intensity, sharpness: sharpness),
            relativeTime: time,
            duration: duration
        )
    }

    private static func parameters(intensity: Float, sharpness: Float) -> [CHHapticEventParameter] {
        [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
        ]
    }
}
