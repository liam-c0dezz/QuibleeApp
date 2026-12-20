import SwiftUI

/// Screen 0: the loading screen. Quib starts as a blurred gray-blue silhouette behind a pane
/// of glass. The glass opens from the middle, he comes into focus, then the name and the
/// loading bar settle. It moves on by itself, or at once on a tap.
@MainActor
struct OnbSplashScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// How far the reveal has got. Each step is one animated change.
    private enum Step: Int, Comparable {
        case dark, silhouette, opening, named
        static func < (a: Step, b: Step) -> Bool { a.rawValue < b.rawValue }
    }

    @State private var step: Step = .dark
    @State private var isWobbling = false
    @State private var fill: CGFloat = 0

    private static let quibSize: CGFloat = 236
    private static let glassInset: CGFloat = -38
    private static let trackSize = CGSize(width: 120, height: 6)
    private static let silhouetteAt: UInt64 = 80_000_000
    private static let openingAt: UInt64 = 1_000_000_000
    private static let namedAt: UInt64 = 1_500_000_000
    private static let leaveAt: UInt64 = 3_500_000_000
    private static let fillSeconds: Double = 2.9

    var body: some View {
        Button {
            QHaptics.shared.play(.navigate)
            model.leaveSplash()
        } label: {
            VStack(spacing: QSpace.xl) {
                quib
                Text("quiblee")
                    .qText(.display, color: QColor.textPrimary)
                    .blur(radius: step >= .named ? 0 : 14)
                    .opacity(step >= .named ? 1 : 0)
                    .offset(y: step >= .named ? 0 : 10)
                track
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { glow }
            .background { QGradient.ground.ignoresSafeArea() }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Quiblee is loading")
        .accessibilityHint("Starts")
        .task { await run() }
    }

    // MARK: Pieces

    private var art: Image { Image(QMascotPose.proud.artName) }

    /// The silhouette, the real picture and the glass, stacked in that order.
    private var quib: some View {
        ZStack {
            art.renderingMode(.template).resizable().scaledToFit()
                .foregroundStyle(QGradient.blue)
                .blur(radius: silhouetteBlur)
                .scaleEffect(step == .dark ? 0.82 : 1)
                .opacity(step == .silhouette ? 1 : 0)
            art.resizable().scaledToFit()
                .blur(radius: step >= .opening ? 0 : 22)
                .opacity(step >= .opening ? 1 : 0)
            glass.padding(Self.glassInset)
        }
        .frame(width: Self.quibSize, height: Self.quibSize)
        .accessibilityHidden(true)
    }

    private var silhouetteBlur: CGFloat {
        switch step {
        case .dark: return 26
        case .silhouette: return 11
        case .opening, .named: return 4
        }
    }

    /// The pane of glass. A soft hole grows from its middle until nothing of it is left.
    private var glass: some View {
        let isOpen = step >= .opening
        return Ellipse()
            .fill(.ultraThinMaterial)
            .overlay {
                Ellipse().fill(
                    LinearGradient(
                        colors: [.white.opacity(0.24), .white.opacity(0.04), QColor.blueLight.opacity(0.14)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
            }
            .overlay {
                Ellipse().strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.6), .white.opacity(0.12)], startPoint: .top, endPoint: .bottom
                    ),
                    lineWidth: 1.5
                )
            }
            .shadow(color: .black.opacity(0.45), radius: 30, y: 30)
            .scaleEffect(x: isWobbling ? 1.05 : 0.97, y: isWobbling ? 0.96 : 1.04)
            .rotationEffect(.degrees(isWobbling ? 3 : -3))
            .mask {
                Rectangle()
                    .overlay {
                        Circle()
                            .scaleEffect(isOpen ? 1.7 : 0.001)
                            .blur(radius: 18)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
            }
            .scaleEffect(step == .dark ? 0.6 : 1)
            .opacity(step == .dark ? 0 : 1)
    }

    private var track: some View {
        Capsule()
            .fill(.white.opacity(0.1))
            .overlay(alignment: .leading) {
                Capsule().fill(QGradient.blue).frame(width: Self.trackSize.width * fill)
            }
            .overlay { Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 1) }
            .frame(width: Self.trackSize.width, height: Self.trackSize.height)
            .clipShape(Capsule())
            .accessibilityHidden(true)
    }

    private var glow: some View {
        RadialGradient(
            colors: [QColor.blue.opacity(0.6), QColor.blueDeep.opacity(0.2), .clear],
            center: .center, startRadius: 0, endRadius: 300
        )
        .scaleEffect(step == .dark ? 0.7 : 1)
        .opacity(step == .dark ? 0 : (step >= .named ? 0.75 : 1))
        .ignoresSafeArea()
    }

    // MARK: Timing

    private func run() async {
        if reduceMotion {
            step = .named
            fill = 1
        } else {
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { isWobbling = true }
            withAnimation(.easeInOut(duration: Self.fillSeconds).delay(0.2)) { fill = 1 }
        }
        do {
            if !reduceMotion {
                try await Task.sleep(nanoseconds: Self.silhouetteAt)
                withAnimation(.spring(response: 0.7, dampingFraction: 0.7)) { step = .silhouette }
                try await Task.sleep(nanoseconds: Self.openingAt - Self.silhouetteAt)
                QHaptics.shared.play(.reelLanded)
                withAnimation(.easeInOut(duration: 1.5)) { step = .opening }
                try await Task.sleep(nanoseconds: Self.namedAt - Self.openingAt)
                withAnimation(.easeOut(duration: 1.1)) { step = .named }
                try await Task.sleep(nanoseconds: Self.leaveAt - Self.namedAt)
            } else {
                try await Task.sleep(nanoseconds: Self.leaveAt - Self.namedAt)
            }
        } catch {
            // The person tapped first, which ends this screen and cancels the wait.
            return
        }
        model.leaveSplash()
    }
}
