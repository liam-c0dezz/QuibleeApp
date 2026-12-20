import SwiftUI
import QuibleeCore

/// "Send your first reel": a centred card over the dimmed map, with Quib sitting on its top
/// edge inside a soft pulsing halo. It has no close button and no "Later", and a tap outside
/// does nothing: it stays until the first reel exists (pasted here or shared from another app).
@MainActor
struct FirstReelPopup: View {
    let onPaste: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    private static let mascotSize: CGFloat = 124
    private static let haloSize: CGFloat = 172
    private static let platforms = ["Instagram", "TikTok", "YouTube"]
    private static let chipBeat = 0.8

    var body: some View {
        ZStack {
            QColor.groundDeep.opacity(0.62)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}
                .accessibilityHidden(true)
            card
                .padding(.horizontal, QSpace.margin)
                .offset(y: shown || reduceMotion ? 0 : 60)
                .scaleEffect(shown || reduceMotion ? 1 : 0.86)
                .opacity(shown ? 1 : 0)
        }
        .onAppear {
            withAnimation(QMotion.reduced(QMotion.bouncy, reduceMotion: reduceMotion)) { shown = true }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var card: some View {
        VStack(spacing: QSpace.m) {
            Text("One thing to do")
                .qText(.label, color: QColor.blueLight)
            Text("Send your first reel.")
                .qText(.title)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Quiblee starts with one reel you saved. It lands on your map as the first node.")
                .qText(.body, color: QColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            platformChips
            QPillButton("Paste a reel link", icon: .plus, style: .primary, haptic: nil, action: onPaste)
                .shineSweep()
                .qPulse(active: true, scale: 1.03)
                .accessibilityHint("Opens a field for the reel's link")
            Text("Or share a reel from Instagram, TikTok or YouTube: tap Share, then Quiblee.")
                .qText(.caption, color: QColor.textMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, QSpace.l)
        .padding(.top, 74)
        .padding(.bottom, QSpace.l)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(LinearGradient(
                    colors: [QColor.slabRaised, QColor.ground], startPoint: .top, endPoint: .bottom
                ))
                .shadow(color: Color.black.opacity(0.65), radius: 35, x: 0, y: 30)
        }
        .qMascotOverlay(alignment: .top) { mascot }
    }

    /// Quib on the card's top edge, above everything, inside a soft halo.
    private var mascot: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [QColor.blueLight.opacity(0.38), QColor.blueLight.opacity(0)],
                    center: .center, startRadius: 0, endRadius: Self.haloSize / 2
                ))
                .frame(width: Self.haloSize, height: Self.haloSize)
                .phaseAnimator([false, true]) { view, wide in
                    view
                        .scaleEffect(reduceMotion ? 1 : (wide ? 1.12 : 0.9))
                        .opacity(reduceMotion ? 0.85 : (wide ? 1 : 0.7))
                } animation: { _ in
                    Animation.easeInOut(duration: 1.3)
                }
            QMascot(pose: .point, size: Self.mascotSize, entrance: .drop)
        }
        .offset(y: -Self.haloSize / 2)
    }

    /// The three platforms light up one after another.
    private var platformChips: some View {
        TimelineView(.periodic(from: .now, by: Self.chipBeat)) { timeline in
            let lit = reduceMotion ? -1 : Int(timeline.date.timeIntervalSinceReferenceDate / Self.chipBeat) % 4
            HStack(spacing: QSpace.s) {
                ForEach(Array(Self.platforms.enumerated()), id: \.offset) { index, name in
                    chip(name, isLit: index == lit)
                }
            }
            .animation(QMotion.reduced(QMotion.bouncy, reduceMotion: reduceMotion), value: lit)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Instagram, TikTok or YouTube")
    }

    private func chip(_ name: String, isLit: Bool) -> some View {
        Text(name)
            .qText(.caption, color: isLit ? QColor.ink : QColor.textPrimary)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(Capsule(style: .continuous).fill(isLit ? QGradient.blue : QGradient.card))
            .offset(y: isLit ? -3 : 0)
    }
}
