import SwiftUI

// Ambient loops. DESIGN.md rule: one ambient loop per screen; all of these hold a still
// frame under Reduce Motion. See DESIGN.md sections 5.2 and 5.4.

private struct QFloatModifier: ViewModifier {
    let amplitude: CGFloat
    let period: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let travel = reduceMotion ? 0 : amplitude
        return content.phaseAnimator([false, true]) { view, isUp in
            view.offset(y: isUp ? -travel : travel)
        } animation: { _ in
            Animation.easeInOut(duration: max(period, 0.2) / 2)
        }
    }
}

private struct QBreatheModifier: ViewModifier {
    let depth: CGFloat
    let period: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let amount = reduceMotion ? 0 : depth
        return content.phaseAnimator([false, true]) { view, isIn in
            view.scaleEffect(
                x: isIn ? 1 - amount * 0.4 : 1,
                y: isIn ? 1 + amount : 1,
                anchor: .bottom
            )
        } animation: { _ in
            Animation.easeInOut(duration: max(period, 0.2) / 2)
        }
    }
}

private struct QSwayModifier: ViewModifier {
    let angle: Double
    let period: Double
    let anchor: UnitPoint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let swing = reduceMotion ? 0 : angle
        return content.phaseAnimator([false, true]) { view, isLeft in
            view.rotationEffect(.degrees(isLeft ? -swing : swing), anchor: anchor)
        } animation: { _ in
            Animation.easeInOut(duration: max(period, 0.2) / 2)
        }
    }
}

private struct QPulseModifier: ViewModifier {
    let isActive: Bool
    let scale: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let peak = isActive ? scale : 1
        return content.phaseAnimator([false, true]) { view, isPeak in
            view
                .scaleEffect(isPeak && !reduceMotion ? peak : 1)
                .opacity(isPeak && isActive && reduceMotion ? 0.7 : 1)
        } animation: { _ in
            Animation.easeInOut(duration: 0.55)
        }
    }
}

private enum QHeartbeatPhase: CaseIterable {
    case rest, first, between, second

    var scale: CGFloat {
        switch self {
        case .rest: return 1
        case .first: return 1.12
        case .between: return 0.98
        case .second: return 1.07
        }
    }

    var animation: Animation {
        switch self {
        case .rest: return .easeOut(duration: 0.7)
        case .first: return .easeOut(duration: 0.12)
        case .between: return .easeIn(duration: 0.1)
        case .second: return .easeOut(duration: 0.14)
        }
    }
}

private struct QHeartbeatModifier: ViewModifier {
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let isLive = isActive && !reduceMotion
        return content.phaseAnimator(QHeartbeatPhase.allCases) { view, phase in
            view.scaleEffect(isLive ? phase.scale : 1)
        } animation: { phase in
            phase.animation
        }
    }
}

private struct QDriftAcrossModifier: ViewModifier {
    let distance: CGFloat
    let period: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let travel = reduceMotion ? 0 : distance / 2
        return content.phaseAnimator([false, true]) { view, isRight in
            view.offset(x: isRight ? travel : -travel)
        } animation: { _ in
            Animation.easeInOut(duration: max(period, 0.2) / 2)
        }
    }
}

/// Fractional progress (0..<1) through a repeating period at a given date.
func qCycleProgress(_ date: Date, period: Double) -> Double {
    let safePeriod = max(period, 0.01)
    return date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: safePeriod) / safePeriod
}

private struct QOrbitModifier: ViewModifier {
    let radius: CGFloat
    let period: Double
    let flatten: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion)) { timeline in
            let angle = qCycleProgress(timeline.date, period: period) * 2 * Double.pi
            let x = reduceMotion ? radius : CGFloat(cos(angle)) * radius
            let y = reduceMotion ? 0 : CGFloat(sin(angle)) * radius * flatten
            content.offset(x: x, y: y)
        }
    }
}

private struct QSpinModifier: ViewModifier {
    let isActive: Bool
    let period: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: nil, paused: !isActive || reduceMotion)) { timeline in
            let degrees = isActive && !reduceMotion ? qCycleProgress(timeline.date, period: period) * 360 : 0
            content.rotationEffect(.degrees(degrees))
        }
    }
}
public extension View {
    /// Gentle vertical hover.
    func qFloat(amplitude: CGFloat = 6, period: Double = 3.2) -> some View {
        modifier(QFloatModifier(amplitude: amplitude, period: period))
    }

    /// Idle breathing: stretches up from the bottom, slightly narrowing.
    func qBreathe(depth: CGFloat = 0.03, period: Double = 3.6) -> some View {
        modifier(QBreatheModifier(depth: depth, period: period))
    }

    /// Pendulum sway around `anchor` (default top, for hanging medallions).
    func qSway(angle: Double = 4, period: Double = 3, anchor: UnitPoint = .top) -> some View {
        modifier(QSwayModifier(angle: angle, period: period, anchor: anchor))
    }

    /// Repeating soft scale pulse while `active`.
    func qPulse(active: Bool, scale: CGFloat = 1.06) -> some View {
        modifier(QPulseModifier(isActive: active, scale: scale))
    }

    /// Double-beat pulse, for streak numerals and live states.
    func qHeartbeat(active: Bool = true) -> some View {
        modifier(QHeartbeatModifier(isActive: active))
    }

    /// Slow horizontal drift, for soft background layers.
    func qDriftAcross(distance: CGFloat = 40, period: Double = 9) -> some View {
        modifier(QDriftAcrossModifier(distance: distance, period: period))
    }

    /// Elliptical orbit around the view's own position.
    func qOrbit(radius: CGFloat = 24, period: Double = 4, flatten: CGFloat = 0.45) -> some View {
        modifier(QOrbitModifier(radius: radius, period: period, flatten: flatten))
    }

    /// Continuous rotation while `active`.
    func qSpin(active: Bool = true, period: Double = 6) -> some View {
        modifier(QSpinModifier(isActive: active, period: period))
    }
}
