import SwiftUI
import QuibleeCore

/// "Send your first reel": a centred white card over the dimmed sky, with the link picture at
/// its top. It has no close button and no "Later", and a tap outside does nothing: it stays
/// until the first reel exists (pasted here or shared from another app).
@MainActor
struct FirstReelPopup: View {
    let onPaste: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    private static let artSize: CGFloat = 104
    private static let platforms = ["Instagram", "TikTok", "YouTube"]
    private static let chipBeat = 0.8

    var body: some View {
        ZStack {
            QColor.ink.opacity(0.38)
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
            QArtView(.link, size: Self.artSize)
            Text("One thing to do")
                .qText(.label, color: QColor.blueDeep)
            Text("Send your first reel.")
                .qText(.title)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Quiblee starts with one reel you saved. It gathers in your sky as the first cloud.")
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
        .padding(.top, QSpace.l)
        .padding(.bottom, QSpace.l)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(QGradient.white)
                .shadow(color: QColor.ink.opacity(0.28), radius: 35, x: 0, y: 30)
        }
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
