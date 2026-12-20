import SwiftUI

// Shared building blocks for the onboarding screens: the two layouts ("talk" and "question"),
// the header, choice cards and a few small motion pieces.

enum OnbLayout {
    /// Height of the header row with the back arrow and the progress bar.
    static let headerHeight: CGFloat = 44
    /// Corner radius of choice cards.
    static let cardRadius: CGFloat = 18
    /// Quib's width on a question screen.
    static let askQuibSize: CGFloat = 84
    /// Height of a one-line choice row.
    static let rowHeight: CGFloat = 60
}

/// The back arrow and the one progress bar, shown from "Hi there!" on.
@MainActor
struct OnbHeader: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        HStack(spacing: QSpace.s) {
            Button {
                model.back()
            } label: {
                QIconView(.arrowLeft, size: 22)
                    .foregroundStyle(QColor.textPrimary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(QPressableStyle(haptic: .navigate))
            .accessibilityLabel("Back")
            QProgressBar(value: model.screen.progress, tint: QColor.blue, height: 10)
                .accessibilityLabel("Setup")
        }
        .frame(height: OnbLayout.headerHeight)
        .padding(.leading, QSpace.margin - QSpace.s)
        .padding(.trailing, QSpace.margin)
    }
}

/// A "talk" screen: the speech bubble above a large Quib in the middle, and one button at the
/// bottom.
@MainActor
struct OnbTalkLayout<Actions: View>: View {
    private let text: String
    private let look: OnbQuibLook
    private let count: Int?
    private let actions: Actions

    init(
        _ text: String, pose: QMascotPose, size: CGFloat, entrance: QMascotMove, count: Int? = nil,
        @ViewBuilder actions: () -> Actions
    ) {
        self.text = text
        look = OnbQuibLook(pose: pose, size: size, entrance: entrance)
        self.count = count
        self.actions = actions()
    }

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: OnbLayout.headerHeight)
            Spacer(minLength: QSpace.m)
            VStack(spacing: QSpace.l) {
                OnbSpeechBubble(text, tail: .down, count: count)
                OnbQuibSpot(look.pose, size: look.size, entrance: look.entrance)
            }
            .padding(.horizontal, QSpace.margin)
            Spacer(minLength: QSpace.m)
            OnbActions { actions }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// A "question" screen: a small Quib in a top corner with his bubble beside him, then the
/// content in a scrolling column, and the button pinned to the bottom.
@MainActor
struct OnbAskLayout<Content: View, Actions: View>: View {
    private let text: String
    private let pose: QMascotPose
    private let onTrailing: Bool
    private let content: Content
    private let actions: Actions

    /// `onTrailing` puts Quib in the top trailing corner; otherwise he stands leading.
    init(
        _ text: String, pose: QMascotPose, onTrailing: Bool,
        @ViewBuilder content: () -> Content, @ViewBuilder actions: () -> Actions
    ) {
        self.text = text
        self.pose = pose
        self.onTrailing = onTrailing
        self.content = content()
        self.actions = actions()
    }

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: OnbLayout.headerHeight)
            quibRow
                .padding(.horizontal, QSpace.margin)
                .padding(.top, QSpace.m)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: QSpace.l) {
                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, QSpace.margin)
                .padding(.vertical, QSpace.l)
            }
            .scrollBounceBehavior(.basedOnSize)
            OnbActions { actions }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var quibRow: some View {
        HStack(alignment: .center, spacing: QSpace.m) {
            if onTrailing {
                Spacer(minLength: 0)
                OnbSpeechBubble(text, tail: .trailing, delay: 0.09)
                spot
            } else {
                spot
                OnbSpeechBubble(text, tail: .leading, delay: 0.09)
                Spacer(minLength: 0)
            }
        }
    }

    private var spot: some View {
        OnbQuibSpot(
            pose, size: OnbLayout.askQuibSize, entrance: onTrailing ? .peekTrailing : .peekLeading,
            facing: onTrailing ? .leading : .trailing
        )
    }
}

/// The buttons pinned to the bottom of a screen.
@MainActor
struct OnbActions<Actions: View>: View {
    private let actions: Actions

    init(@ViewBuilder _ actions: () -> Actions) {
        self.actions = actions()
    }

    var body: some View {
        VStack(spacing: QSpace.s) {
            actions
        }
        .padding(.horizontal, QSpace.margin)
        .padding(.top, QSpace.m)
        .padding(.bottom, QSpace.s)
    }
}

/// "Continue": a light navigate tap, disabled until the screen is answered.
@MainActor
struct OnbContinue: View {
    private let title: String
    private let isEnabled: Bool
    @Environment(OnboardingModel.self) private var model

    init(_ title: String = "Continue", isEnabled: Bool = true) {
        self.title = title
        self.isEnabled = isEnabled
    }

    var body: some View {
        QPillButton(title, haptic: .navigate) { model.next() }
            .disabled(!isEnabled)
    }
}

/// The small capital line above a heading.
@MainActor
struct OnbKicker: View {
    private let text: String
    private let color: Color

    init(_ text: String, color: Color = QColor.textMuted) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text)
            .qText(.label, color: color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A screen heading.
@MainActor
struct OnbHeading: View {
    private let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .qText(.title)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A choice card: gray at rest, gray-blue when chosen. Plays a selection tick on press and
/// gives a small pop when chosen.
@MainActor
struct OnbChoiceCard<Label: View>: View {
    private let isSelected: Bool
    private let accessibilityText: String
    private let action: () -> Void
    private let label: Label
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        isSelected: Bool, accessibilityText: String, action: @escaping () -> Void,
        @ViewBuilder label: () -> Label
    ) {
        self.isSelected = isSelected
        self.accessibilityText = accessibilityText
        self.action = action
        self.label = label()
    }

    var body: some View {
        Button(action: action) {
            label
                .environment(\.qSurfaceIsLight, isSelected)
                .frame(maxWidth: .infinity, minHeight: OnbLayout.rowHeight)
                .background {
                    RoundedRectangle(cornerRadius: OnbLayout.cardRadius, style: .continuous)
                        .fill(isSelected ? QGradient.blue : QGradient.card)
                        .shadow(color: QColor.groundDeep.opacity(0.5), radius: 12, x: 0, y: 8)
                }
                .contentShape(RoundedRectangle(cornerRadius: OnbLayout.cardRadius, style: .continuous))
        }
        .buttonStyle(QPressableStyle(haptic: .select))
        .qSquash(trigger: isSelected, intensity: 0.4)
        .animation(QMotion.reduced(QMotion.bouncy, reduceMotion: reduceMotion), value: isSelected)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A number that counts up from zero when it appears, easing out over 0.9 seconds.
@MainActor
struct OnbCountUp: View {
    private let target: Int
    private let suffix: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double = 0

    init(_ target: Int, suffix: String = "") {
        self.target = target
        self.suffix = suffix
    }

    var body: some View {
        OnbCountingText(value: shown, suffix: suffix)
            .onAppear {
                guard !reduceMotion else {
                    shown = Double(target)
                    return
                }
                withAnimation(.easeOut(duration: 0.9).delay(0.2)) { shown = Double(target) }
            }
            .accessibilityLabel("\(target)\(suffix)")
    }
}

/// Text whose number SwiftUI interpolates frame by frame.
private struct OnbCountingText: View, Animatable {
    var value: Double
    let suffix: String

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text("\(Int(value.rounded()))\(suffix)")
            .monospacedDigit()
    }
}

/// A light band that sweeps across the main button now and then, as in the preview.
private struct OnbShine: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let sweep = 1.26
    private static let rest = 1.54

    func body(content: Content) -> some View {
        content.overlay {
            if !reduceMotion {
                GeometryReader { proxy in
                    LinearGradient(
                        colors: [Color.clear, QColor.brightLight.opacity(0.6), Color.clear],
                        startPoint: .leading, endPoint: .trailing
                    )
                    .frame(width: proxy.size.width * 0.4)
                    .phaseAnimator([false, true]) { band, isAcross in
                        band.offset(x: proxy.size.width * (isAcross ? 1.3 : -0.6))
                    } animation: { isAcross in
                        isAcross ? Animation.easeInOut(duration: Self.sweep).delay(Self.rest) : nil
                    }
                }
                .clipShape(Capsule(style: .continuous))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }
}

extension View {
    /// The sweeping shine used on "Get started" and "Open Quiblee".
    func onbShine() -> some View {
        modifier(OnbShine())
    }
}

/// A plain progress bar with no motion of its own, so a screen can fill it at its own pace.
@MainActor
struct OnbFillBar: View {
    private let value: Double
    private let fill: LinearGradient

    private static let height: CGFloat = 10

    init(value: Double, fill: LinearGradient = QGradient.blue) {
        self.value = value
        self.fill = fill
    }

    var body: some View {
        Capsule(style: .continuous)
            .fill(QColor.slabRaised)
            .overlay(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(fill)
                    .scaleEffect(x: min(max(value, 0), 1), y: 1, anchor: .leading)
            }
            .clipShape(Capsule(style: .continuous))
            .frame(height: Self.height)
            .accessibilityElement(children: .ignore)
            .accessibilityValue("\(Int((min(max(value, 0), 1) * 100).rounded())) percent")
    }
}
