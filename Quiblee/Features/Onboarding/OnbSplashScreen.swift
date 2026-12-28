import SwiftUI

/// Slide 0: the intro, on a fog sky, about 5.8 seconds long. Quib starts as a dark blurred
/// silhouette behind a round pane of frosted glass. The glass opens slowly from the middle
/// while he comes into focus in front of it, then the name and the loading bar settle, with
/// clouds along the bottom. It moves on by itself, or at once on a tap.
///
/// The silhouette is his own picture tinted ink; the real Quib is drawn by `OnbQuibStage`
/// above everything and is let through when the glass starts to open.
@MainActor
struct OnbSplashScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.qSky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// How far the reveal has got. Each step is one animated change.
    private enum Step: Int, Comparable {
        case hidden, dim, formed, opening, unveiled, clearing, named, bare
        static func < (a: Step, b: Step) -> Bool { a.rawValue < b.rawValue }
    }

    /// One beat of the intro: when it starts, in seconds, and how long its change takes.
    private struct Beat {
        let step: Step
        let at: Double
        let seconds: Double
    }

    @State private var step: Step = .hidden
    @State private var isWobbling = false
    @State private var fill: CGFloat = 0

    private static let beats = [
        Beat(step: .dim, at: 0.05, seconds: 0.7),
        Beat(step: .formed, at: 0.75, seconds: 1.85),
        Beat(step: .opening, at: 1.75, seconds: 2.8),
        Beat(step: .unveiled, at: 2.3, seconds: 0.3),
        Beat(step: .clearing, at: 2.6, seconds: 1.45),
        Beat(step: .named, at: 3.7, seconds: 1.3),
        Beat(step: .bare, at: 4.6, seconds: 0.6)
    ]
    private static let leaveAt = 5.8
    private static let reducedLeaveAt = 2.0
    private static let fillSeconds = 5.0
    private static let stageSize: CGFloat = 250
    private static let quibSize: CGFloat = 200
    private static let reelsSize: CGFloat = 96
    private static let trackSize = CGSize(width: 120, height: 6)
    private static let nanosecondsPerSecond = 1_000_000_000.0

    var body: some View {
        Button {
            QHaptics.shared.play(.navigate)
            model.leaveSplash()
        } label: {
            VStack(spacing: QSpace.m) {
                QArtView(.reels, size: Self.reelsSize)
                stage
                wordmark
                track
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(alignment: .bottom) { OnbCloudBank() }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Quiblee is loading")
        .accessibilityHint("Starts")
        .task { await run() }
    }

    // MARK: Pieces

    /// The silhouette, Quib's spot and the glass, stacked in that order. Quib himself is
    /// drawn above the glass by the flow.
    private var stage: some View {
        ZStack {
            silhouette
            OnbQuibSpot(.idle, size: Self.quibSize)
            glass
        }
        .frame(width: Self.stageSize, height: Self.stageSize)
        .accessibilityHidden(true)
    }

    private var silhouette: some View {
        Image(QMascotPose.idle.artName)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(QColor.ink)
            .frame(width: Self.quibSize)
            .blur(radius: silhouetteBlur)
            .scaleEffect(step >= .formed ? 1 : 0.94)
            .opacity(silhouetteOpacity)
    }

    private var silhouetteBlur: CGFloat {
        switch step {
        case .hidden: return 16
        case .dim: return 13
        default: return 5
        }
    }

    private var silhouetteOpacity: Double {
        switch step {
        case .hidden, .clearing, .named, .bare: return 0
        case .dim: return 0.5
        case .formed, .opening, .unveiled: return 0.6
        }
    }

    /// The round pane of frosted glass. A soft hole grows from its middle, then what is left
    /// of it fades.
    private var glass: some View {
        Circle()
            .fill(.ultraThinMaterial)
            .overlay {
                Circle().fill(
                    LinearGradient(
                        colors: [.white.opacity(0.55), .white.opacity(0.1), .white.opacity(0.3)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
            }
            .overlay { Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1.5) }
            .shadow(color: QColor.ink.opacity(0.16), radius: 25, x: 0, y: 22)
            .scaleEffect(isWobbling ? 1.03 : 1)
            .mask { glassMask }
            .opacity(step >= .bare ? 0 : 1)
    }

    private var glassMask: some View {
        Rectangle()
            .overlay {
                Circle()
                    .scaleEffect(step >= .opening ? 1.7 : 0.001)
                    .blur(radius: 18)
                    .blendMode(.destinationOut)
            }
            .compositingGroup()
    }

    private var wordmark: some View {
        Text("quiblee")
            .qText(.display, color: sky.onSky)
            .blur(radius: step >= .named ? 0 : 12)
            .opacity(step >= .named ? 1 : 0)
            .offset(y: step >= .named ? 0 : 10)
    }

    private var track: some View {
        Capsule()
            .fill(.white.opacity(0.5))
            .overlay(alignment: .leading) {
                Rectangle().fill(QColor.ink).scaleEffect(x: fill, y: 1, anchor: .leading)
            }
            .frame(width: Self.trackSize.width, height: Self.trackSize.height)
            .clipShape(Capsule())
            .accessibilityHidden(true)
    }

    // MARK: Timing

    private func run() async {
        do {
            if reduceMotion {
                step = .bare
                fill = 1
                model.unveilQuib()
                try await Self.sleep(Self.reducedLeaveAt)
            } else {
                try await play()
            }
        } catch {
            // The person tapped first, which ends this slide and cancels the wait.
            return
        }
        model.leaveSplash()
    }

    /// Plays the beats in order, then waits out the rest of the intro.
    private func play() async throws {
        withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) { isWobbling = true }
        withAnimation(.easeInOut(duration: Self.fillSeconds).delay(0.2)) { fill = 1 }
        var elapsed = 0.0
        for beat in Self.beats {
            try await Self.sleep(beat.at - elapsed)
            elapsed = beat.at
            if beat.step == .opening { QHaptics.shared.play(.reelLanded) }
            if beat.step == .unveiled { model.unveilQuib() }
            withAnimation(.easeInOut(duration: beat.seconds)) { step = beat.step }
        }
        try await Self.sleep(Self.leaveAt - elapsed)
    }

    private static func sleep(_ seconds: Double) async throws {
        try await Task.sleep(nanoseconds: UInt64(max(seconds, 0) * nanosecondsPerSecond))
    }
}

/// The bank of clouds along the bottom of the intro. Each is the cloud picture, bobbing
/// slowly at its own pace.
private struct OnbCloudBank: View {
    private struct Cloud {
        let left: CGFloat
        let width: CGFloat
        let period: Double
    }

    private static let clouds = [
        Cloud(left: -0.16, width: 0.52, period: 6.0), Cloud(left: 0.14, width: 0.62, period: 7.2),
        Cloud(left: 0.5, width: 0.56, period: 5.4), Cloud(left: 0.78, width: 0.48, period: 6.6)
    ]
    private static let height: CGFloat = 170
    private static let sink: CGFloat = 40

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottomLeading) {
                Color.clear
                ForEach(Array(Self.clouds.enumerated()), id: \.offset) { _, cloud in
                    Image("QuibCloud")
                        .resizable()
                        .scaledToFit()
                        .frame(width: proxy.size.width * cloud.width)
                        .qFloat(amplitude: 3, period: cloud.period)
                        .offset(x: proxy.size.width * cloud.left, y: Self.sink)
                }
            }
        }
        .frame(height: Self.height)
        .ignoresSafeArea(edges: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
