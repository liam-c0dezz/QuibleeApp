import SwiftUI
import QuibleeCore

// Small motion and control pieces shared by the map, its pop-ups and its sheets.

/// A soft light band that sweeps across a pill button every few seconds, as on the preview's
/// main buttons. It only runs while `active`, and never with Reduce Motion.
private struct ShineSweepModifier: ViewModifier {
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let period = 2.8

    func body(content: Content) -> some View {
        content.overlay {
            if active && !reduceMotion {
                GeometryReader { proxy in
                    TimelineView(.animation) { timeline in
                        band(width: proxy.size.width, date: timeline.date)
                    }
                }
                .clipShape(Capsule(style: .continuous))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .transition(.opacity)
            }
        }
    }

    /// The band rests for the first half of each period, then crosses the button.
    private func band(width: CGFloat, date: Date) -> some View {
        let cycle = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Self.period) / Self.period
        let travel = max(0, (cycle - 0.55) / 0.45)
        let bandWidth = width * 0.4
        let x = -bandWidth + (width + bandWidth * 2) * travel
        return LinearGradient(
            colors: [QColor.brightLight.opacity(0), QColor.brightLight.opacity(0.55), QColor.brightLight.opacity(0)],
            startPoint: .leading, endPoint: .trailing
        )
        .frame(width: bandWidth)
        .rotationEffect(.degrees(12))
        .offset(x: x - bandWidth / 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

extension View {
    /// The preview's "shine" on a main button.
    func shineSweep(active: Bool = true) -> some View {
        modifier(ShineSweepModifier(active: active))
    }
}

/// The round 44 point icon button of the map's top bar.
struct MapRoundButton: View {
    let icon: QIcon
    let label: String
    var iconSize: CGFloat = 18
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            QIconView(icon, size: iconSize)
                .foregroundStyle(QColor.textPrimary)
                .frame(width: 44, height: 44)
                .background {
                    Circle()
                        .fill(QGradient.card)
                        .shadow(color: Color.black.opacity(0.35), radius: 10, x: 0, y: 5)
                }
                .contentShape(Circle())
        }
        .buttonStyle(QPressableStyle(haptic: nil, pressedScale: 0.9))
        .accessibilityLabel(label)
    }
}
