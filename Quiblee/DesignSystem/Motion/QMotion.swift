import SwiftUI

/// Named motion tokens. Mass decides speed. See DESIGN.md section 5.1.
public enum QMotion {
    /// Press response, toggles, selection.
    public static let snap = Animation.spring(response: 0.22, dampingFraction: 0.9, blendDuration: 0)
    /// Default UI motion.
    public static let spring = Animation.spring(response: 0.38, dampingFraction: 0.78, blendDuration: 0)
    /// Mascot, chips landing, celebration.
    public static let bouncy = Animation.spring(response: 0.45, dampingFraction: 0.58, blendDuration: 0)
    /// Cards and anything with mass.
    public static let heavy = Animation.spring(response: 0.6, dampingFraction: 0.7, blendDuration: 0)
    /// Ambient loops. Callers add `repeatForever(autoreverses: true)`.
    public static let drift = Animation.easeInOut(duration: 2.6)
    /// Coming to rest after a set piece.
    public static let settle = Animation.spring(response: 0.7, dampingFraction: 0.86, blendDuration: 0)
    /// Mask wipes and image reveals.
    public static let reveal = Animation.timingCurve(0.7, 0, 0.2, 1, duration: 0.65)
    /// Monument type and full-screen beats.
    public static let monument = Animation.spring(response: 0.9, dampingFraction: 0.72, blendDuration: 0)

    /// Replacement used for every token when Reduce Motion is on.
    public static let reducedFallback = Animation.easeInOut(duration: 0.2)

    /// Maximum number of items that receive their own stagger delay.
    public static let staggerCap = 8

    /// Default spring delayed by `index * base`, capped at `staggerCap` items.
    public static func stagger(_ index: Int, base: Double = 0.045) -> Animation {
        let clamped = min(max(index, 0), staggerCap)
        return spring.delay(Double(clamped) * base)
    }

    /// Any token, with a delay. Useful for set-piece beats.
    public static func beat(_ animation: Animation, at seconds: Double) -> Animation {
        animation.delay(seconds)
    }

    /// Returns a short cross-fade when Reduce Motion is on, otherwise the animation unchanged.
    public static func reduced(_ animation: Animation, reduceMotion: Bool) -> Animation {
        reduceMotion ? reducedFallback : animation
    }

    /// Ambient loop, or nil when Reduce Motion is on so the caller holds a still frame.
    public static func ambient(period: Double, reduceMotion: Bool) -> Animation? {
        guard !reduceMotion else { return nil }
        return Animation.easeInOut(duration: max(period, 0.1) / 2).repeatForever(autoreverses: true)
    }
}

public extension View {
    /// `withAnimation` equivalent for state-driven modifiers that should honour Reduce Motion.
    func qAnimation<V: Equatable>(_ animation: Animation, value: V, reduceMotion: Bool) -> some View {
        self.animation(QMotion.reduced(animation, reduceMotion: reduceMotion), value: value)
    }
}

/// Runs a state change with a token, honouring Reduce Motion.
public func qWithAnimation<Result>(
    _ animation: Animation,
    reduceMotion: Bool,
    _ body: () throws -> Result
) rethrows -> Result {
    try withAnimation(QMotion.reduced(animation, reduceMotion: reduceMotion), body)
}
