import SwiftUI
import QuibleeCore

// The pieces of the home screen that sit over the sky map: the sky cover chip, the headline
// with Quib's slot beside it, and the dock at the bottom.

/// Sky cover as eight dots and "3/8 cloud". A sun-yellow dot is clear sky; a gray one is cloud.
/// Tapping it opens today's drift.
struct SkyCoverChip: View {
    let cover: Int
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let dot: CGFloat = 7

    var body: some View {
        Button(action: action) {
            HStack(spacing: QSpace.s) {
                HStack(spacing: 3) {
                    ForEach(0..<HomeWeather.fullCover, id: \.self) { index in
                        Circle()
                            .fill(index < HomeWeather.fullCover - cover ? QColor.bright : QColor.mist)
                            .frame(width: Self.dot, height: Self.dot)
                    }
                }
                .accessibilityHidden(true)
                Text("\(cover)/\(HomeWeather.fullCover) cloud")
                    .qText(.bodyStrong, color: QColor.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .contentTransition(.numericText(value: Double(cover)))
            }
            .padding(.horizontal, QSpace.m)
            .frame(minHeight: 44)
            .background {
                Capsule(style: .continuous)
                    .fill(QGradient.card)
                    .shadow(color: QColor.ink.opacity(0.16), radius: 10, x: 0, y: 5)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(QPressableStyle(haptic: nil, pressedScale: 0.94))
        .animation(QMotion.reduced(QMotion.spring, reduceMotion: reduceMotion), value: cover)
        .accessibilityLabel("Sky cover \(cover) of \(HomeWeather.fullCover)")
        .accessibilityHint("Opens today's drift")
    }
}

/// The headline on the sky, with Quib's own slot at its trailing end.
///
/// The slot always keeps its room, so the headline never moves and Quib never covers or sits
/// behind anything. It is empty except for the few seconds of a visit.
struct HomeHeadline: View {
    let text: String
    let visit: QMascotPose?

    @Environment(\.qSky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let mascotWidth: CGFloat = 72

    var body: some View {
        HStack(alignment: .center, spacing: QSpace.m) {
            Text(text)
                .qText(.title, color: sky.onSky)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .qSlideSwap(text, from: .bottom)
                .accessibilityAddTraits(.isHeader)
            ZStack {
                if let visit {
                    QMascot(pose: visit, size: Self.mascotWidth, entrance: reduceMotion ? nil : .drop)
                        .transition(.opacity)
                }
            }
            .frame(width: Self.mascotWidth, height: Self.mascotWidth * QMascot.aspect)
            .accessibilityHidden(true)
        }
        .allowsHitTesting(false)
    }
}

/// The dock at the bottom of the sky: Drift, Climate, and the round "add a reel" button.
struct HomeDock: View {
    let onDrift: () -> Void
    let onClimate: () -> Void
    let onAdd: () -> Void

    var body: some View {
        HStack(spacing: QSpace.xs) {
            tab("Drift", icon: .squares2x2, hint: "Opens today's drops", action: onDrift)
            tab("Climate", icon: .chartBar, hint: "Opens your week of skies", action: onClimate)
            Button(action: onAdd) {
                QIconView(.plus, size: 20)
                    .foregroundStyle(QColor.white)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(QColor.ink))
                    .contentShape(Circle())
            }
            .buttonStyle(QPressableStyle(haptic: nil, pressedScale: 0.9))
            .accessibilityLabel("Add a reel")
            .accessibilityHint("Paste a link to a reel you saved")
        }
        .padding(6)
        .background {
            Capsule(style: .continuous)
                .fill(QGradient.card)
                .shadow(color: QColor.ink.opacity(0.18), radius: 14, x: 0, y: 8)
        }
    }

    private func tab(_ title: String, icon: QIcon, hint: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                QIconView(icon, size: 18)
                    .accessibilityHidden(true)
                Text(title)
                    .lineLimit(1)
            }
            .qText(.bodyStrong, color: QColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(Capsule())
        }
        .buttonStyle(QPressableStyle(haptic: nil, pressedScale: 0.94))
        .accessibilityLabel(title)
        .accessibilityHint(hint)
    }
}
