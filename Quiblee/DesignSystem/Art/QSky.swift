import SwiftUI

/// The nine skies. Every screen sits on one; the sky says how the moment feels.
public enum QSky: String, CaseIterable, Sendable {
    case dawn, clear, overcast, rain, fog, snow, storm, dusk, night

    /// Top-to-bottom colours of the sky.
    public var colors: [Color] {
        switch self {
        case .dawn: return [Color(hex: 0xFFB38A), Color(hex: 0xFFD9B8), Color(hex: 0xCFE3FF)]
        case .clear: return [Color(hex: 0x7FB6F5), Color(hex: 0xBFD9FF), Color(hex: 0xF4F8FD)]
        case .overcast: return [Color(hex: 0xAEBBCF), Color(hex: 0xD4DCE8), Color(hex: 0xF1F4F8)]
        case .rain: return [Color(hex: 0x3F5F8F), Color(hex: 0x6F8FBD), Color(hex: 0xA9BEDD)]
        case .fog: return [Color(hex: 0xC4CCD8), Color(hex: 0xE2E6EC), Color(hex: 0xF6F7F9)]
        case .snow: return [Color(hex: 0xA9C4EA), Color(hex: 0xDCE8F7), Color(hex: 0xFFFFFF)]
        case .storm: return [Color(hex: 0x1F2A44), Color(hex: 0x3B4A6B), Color(hex: 0x6B7A99)]
        case .dusk: return [Color(hex: 0x5B4B9A), Color(hex: 0xC878B0), Color(hex: 0xFFB9A3)]
        case .night: return [Color(hex: 0x0E1736), Color(hex: 0x23306A), Color(hex: 0x4A4F9C)]
        }
    }

    public var gradient: LinearGradient {
        LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }

    /// True when text placed straight on this sky must be white.
    public var isDark: Bool {
        switch self {
        case .rain, .storm, .dusk, .night: return true
        case .dawn, .clear, .overcast, .fog, .snow: return false
        }
    }

    /// Colour for text placed straight on this sky (not on a card).
    public var onSky: Color { isDark ? .white : QColor.ink }

    /// What falls from this sky, if anything.
    public var fall: QSkyFall? {
        switch self {
        case .rain, .storm: return .rain
        case .snow: return .snow
        default: return nil
        }
    }
}

/// What falls from a sky.
public enum QSkyFall: Sendable {
    case rain, snow
}

/// A full-screen sky: the gradient, a few clouds drifting across, and rain or snow where
/// the sky calls for it. Clouds are the `QuibCloud` picture, not drawn shapes.
/// With Reduce Motion the clouds stand still and nothing falls.
public struct QSkyBackground: View {
    private let sky: QSky
    private let cloudCount: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ sky: QSky = .clear, clouds: Int = 5) {
        self.sky = sky
        self.cloudCount = min(max(clouds, 0), 10)
    }

    public var body: some View {
        GeometryReader { proxy in
            ZStack {
                sky.gradient
                ForEach(0..<cloudCount, id: \.self) { index in
                    QDriftingCloud(index: index, area: proxy.size, dimmed: sky.isDark)
                }
                if let fall = sky.fall, !reduceMotion {
                    QFallLayer(fall: fall, area: proxy.size)
                }
            }
            .animation(QMotion.reduced(.easeInOut(duration: 0.9), reduceMotion: reduceMotion), value: sky)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// One cloud that drifts slowly from side to side at its own height and speed.
private struct QDriftingCloud: View {
    let index: Int
    let area: CGSize
    let dimmed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var seed: Double { Double((index * 37 + 11) % 100) / 100 }
    private var width: CGFloat { 90 + CGFloat(seed) * 120 }
    private var height: CGFloat { area.height * (0.06 + 0.16 * CGFloat(index % 5)) }
    private var period: Double { 16 + seed * 18 }

    var body: some View {
        let travel = area.width * 0.22
        let start = area.width * CGFloat(seed) - area.width / 2
        let cloud = Image("QuibCloud")
            .resizable()
            .scaledToFit()
            .frame(width: width)
            .opacity(dimmed ? 0.35 : 0.7 - seed * 0.3)
            .position(x: area.width / 2 + start, y: height)
        if reduceMotion {
            cloud
        } else {
            cloud.phaseAnimator([false, true]) { view, moved in
                view.offset(x: moved ? travel : -travel)
            } animation: { _ in
                .easeInOut(duration: period)
            }
        }
    }
}

/// Rain or snow. Each drop is a small capsule that falls on a loop at its own speed.
private struct QFallLayer: View {
    let fall: QSkyFall
    let area: CGSize

    private static let count = 26

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<Self.count, id: \.self) { index in
                    drop(index: index, now: now)
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func drop(index: Int, now: Double) -> some View {
        let seed = Double((index * 53 + 7) % 97) / 97
        let speed = fall == .rain ? 0.9 + seed * 0.7 : 0.12 + seed * 0.1
        let progress = (now * speed + seed * 5).truncatingRemainder(dividingBy: 1)
        let x = area.width * CGFloat((seed * 7).truncatingRemainder(dividingBy: 1))
        let sway = fall == .snow ? CGFloat(sin(now + seed * 9)) * 10 : 0
        let size: CGSize = fall == .rain ? CGSize(width: 2, height: 16) : CGSize(width: 5, height: 5)
        return Capsule(style: .continuous)
            .fill(Color.white.opacity(fall == .rain ? 0.5 : 0.9))
            .frame(width: size.width, height: size.height)
            .position(x: x + sway, y: (area.height + 40) * CGFloat(progress) - 20)
    }
}

private struct QSkyKey: EnvironmentKey {
    static let defaultValue: QSky = .clear
}

public extension EnvironmentValues {
    /// The sky the current screen sits on. Read it to pick `sky.onSky` for text that is not
    /// on a card.
    var qSky: QSky {
        get { self[QSkyKey.self] }
        set { self[QSkyKey.self] = newValue }
    }
}

public extension View {
    /// Puts this screen on `sky` and tells its content which sky that is.
    func qSky(_ sky: QSky, clouds: Int = 5) -> some View {
        background { QSkyBackground(sky, clouds: clouds) }
            .environment(\.qSky, sky)
    }
}
