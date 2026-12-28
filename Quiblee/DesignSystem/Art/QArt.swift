import SwiftUI

/// The illustrations. Each one is a finished picture from the Fluent Emoji 3D set (MIT
/// licence, see docs/THIRD_PARTY.md) stored in `Art.xcassets`. Nothing here is drawn in code.
public enum QArt: String, CaseIterable, Sendable {
    case reels = "ArtReels"
    case send = "ArtSend"
    case umbrella = "ArtUmbrella"
    case hourglass = "ArtHourglass"
    case compass = "ArtCompass"
    case clock = "ArtClock"
    case link = "ArtLink"
    case sunCloud = "ArtSunCloud"
    case rainbow = "ArtRainbow"
}

/// Shows one illustration with a soft shadow and a slow float. It is decoration, so it is
/// hidden from VoiceOver. Still with Reduce Motion.
public struct QArtView: View {
    private let art: QArt
    private let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let floatPeriod = 5.0
    private static let floatRise: CGFloat = 6

    public init(_ art: QArt, size: CGFloat = 140) {
        self.art = art
        self.size = max(size, 24)
    }

    public var body: some View {
        picture
            .frame(width: size, height: size)
            .shadow(color: QColor.ink.opacity(0.22), radius: 12, x: 0, y: 12)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var picture: some View {
        let image = Image(art.rawValue).resizable().interpolation(.high).scaledToFit()
        if reduceMotion {
            image
        } else {
            image.phaseAnimator([false, true]) { view, isUp in
                view.offset(y: isUp ? -Self.floatRise : 0).rotationEffect(.degrees(isUp ? 3 : -1))
            } animation: { _ in
                .easeInOut(duration: Self.floatPeriod / 2)
            }
        }
    }
}
