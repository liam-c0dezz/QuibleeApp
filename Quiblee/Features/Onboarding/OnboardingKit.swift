import SwiftUI

// Shared building blocks for the onboarding slides: the slide layout, the header, the buttons,
// the choice rows and a few small pieces. Text set straight on the sky takes its colour from
// the sky (`sky.onSky`); text on a card is ink.

enum OnbLayout {
    /// Height of the header row with the back arrow and the progress bar.
    static let headerHeight: CGFloat = 44
    /// Corner radius of cards and choice rows.
    static let cardRadius: CGFloat = 22
    /// Least height of a choice row.
    static let rowHeight: CGFloat = 58
    /// Quib's width on a question slide.
    static let askQuibSize: CGFloat = 150
    /// Side of the picture between Quib and the headline.
    static let artSize: CGFloat = 104
    /// Widest a sub line runs before it wraps.
    static let subWidth: CGFloat = 330
    static let headlineFont = Font.system(.largeTitle, design: .default, weight: .heavy)
}

/// Where Quib stands across the top of a slide.
enum OnbSide {
    case leading, center, trailing

    /// He faces into the slide: toward the leading side when he stands trailing.
    var facing: QMascotFacing { self == .trailing ? .leading : .trailing }

    var entrance: QMascotMove {
        switch self {
        case .leading: return .peekLeading
        case .center: return .hop
        case .trailing: return .peekTrailing
        }
    }
}

/// The back button and the one progress bar, shown from the first question on.
@MainActor
struct OnbHeader: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.qSky) private var sky
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let buttonSize: CGFloat = 44

    var body: some View {
        HStack(spacing: QSpace.m) {
            Button {
                model.back()
            } label: {
                QIconView(.arrowLeft, size: 20)
                    .foregroundStyle(QColor.ink)
                    .frame(width: Self.buttonSize, height: Self.buttonSize)
                    .background {
                        Circle().fill(QGradient.card)
                            .shadow(color: QColor.ink.opacity(0.14), radius: 8, x: 0, y: 4)
                    }
                    .contentShape(Circle())
            }
            .buttonStyle(QPressableStyle(haptic: .navigate))
            .accessibilityLabel("Back")
            OnbFillBar(value: model.screen.progress, fill: sky.onSky)
                .animation(QMotion.reduced(QMotion.heavy, reduceMotion: reduceMotion), value: model.screen)
                .accessibilityLabel("Setup")
        }
        .frame(height: OnbLayout.headerHeight)
        .padding(.horizontal, QSpace.margin)
    }
}

/// One slide: Quib on his side, a picture, the headline and sub line on the sky, then the
/// slide's own content, with the buttons pinned to the bottom. `contentFirst` puts the content
/// straight under Quib, above the headline.
@MainActor
struct OnbSlide<Content: View, Actions: View>: View {
    private let title: String
    private let sub: String?
    private let pose: QMascotPose
    private let size: CGFloat
    private let side: OnbSide
    private let art: QArt?
    private let contentFirst: Bool
    private let content: Content
    private let actions: Actions
    @Environment(\.onbScreen) private var screen

    init(
        _ title: String, sub: String? = nil, pose: QMascotPose, size: CGFloat = OnbLayout.askQuibSize,
        side: OnbSide, art: QArt?, contentFirst: Bool = false,
        @ViewBuilder content: () -> Content, @ViewBuilder actions: () -> Actions
    ) {
        self.title = title
        self.sub = sub
        self.pose = pose
        self.size = size
        self.side = side
        self.art = art
        self.contentFirst = contentFirst
        self.content = content()
        self.actions = actions()
    }

    var body: some View {
        VStack(spacing: 0) {
            if screen.showsHeader {
                Color.clear.frame(height: OnbLayout.headerHeight)
            }
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: QSpace.m) {
                    quibRow
                    if let art {
                        QArtView(art, size: OnbLayout.artSize)
                            .frame(maxWidth: .infinity)
                            .qAppear(index: 0)
                    }
                    if contentFirst { content }
                    OnbHeadline(title, centred: side == .center)
                    if let sub {
                        OnbSub(sub, centred: side == .center)
                            .qAppear(index: 1)
                    }
                    if !contentFirst { content }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, QSpace.margin)
                .padding(.vertical, QSpace.m)
            }
            .scrollBounceBehavior(.basedOnSize)
            OnbActions { actions }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var quibRow: some View {
        HStack(spacing: 0) {
            if side != .leading { Spacer(minLength: 0) }
            OnbQuibSpot(pose, size: size, entrance: side.entrance, facing: side.facing)
            if side != .trailing { Spacer(minLength: 0) }
        }
    }
}

/// The buttons pinned to the bottom of a slide.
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

/// A slide's main button: ink on a light sky, frosted white on a dark one.
@MainActor
struct OnbMainButton: View {
    private let title: String
    private let icon: QIcon?
    private let haptic: QHaptic?
    private let action: () -> Void
    @Environment(\.qSky) private var sky

    init(_ title: String, icon: QIcon? = nil, haptic: QHaptic? = .navigate, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.haptic = haptic
        self.action = action
    }

    var body: some View {
        QPillButton(title, icon: icon, style: sky.isDark ? .secondary : .primary, haptic: haptic, action: action)
    }
}

/// "Continue": moves to the next slide, disabled until the slide is answered.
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
        OnbMainButton(title) { model.next() }
            .disabled(!isEnabled)
    }
}

/// A choice row: frosted white at rest, ink with white text when chosen. Plays a selection
/// tick on press and grows slightly when chosen.
@MainActor
struct OnbChoiceRow: View {
    private let option: OnbOption
    private let isSelected: Bool
    private let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let chosenScale: CGFloat = 1.03

    init(_ option: OnbOption, isSelected: Bool, action: @escaping () -> Void) {
        self.option = option
        self.isSelected = isSelected
        self.action = action
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: OnbLayout.cardRadius, style: .continuous)
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: QSpace.xxs) {
                Text(option.title)
                    .qText(.headline, color: isSelected ? Color.white : QColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if !option.detail.isEmpty {
                    Text(option.detail)
                        .qText(.caption, color: isSelected ? Color.white.opacity(0.78) : QColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: OnbLayout.rowHeight, alignment: .leading)
            .padding(.horizontal, QSpace.l)
            .padding(.vertical, QSpace.xs)
            .background {
                shape.fill(isSelected ? AnyShapeStyle(QColor.ink) : AnyShapeStyle(QGradient.card))
                    .shadow(color: QColor.ink.opacity(0.14), radius: 12, x: 0, y: 8)
            }
            .contentShape(shape)
        }
        .buttonStyle(QPressableStyle(haptic: .select))
        .scaleEffect(isSelected && !reduceMotion ? Self.chosenScale : 1)
        .animation(QMotion.reduced(QMotion.bouncy, reduceMotion: reduceMotion), value: isSelected)
        .accessibilityLabel(option.detail.isEmpty ? option.title : "\(option.title), \(option.detail)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension View {
    /// The frosted white card behind a group of ink text.
    func onbCard() -> some View {
        background {
            RoundedRectangle(cornerRadius: OnbLayout.cardRadius, style: .continuous)
                .fill(QGradient.card)
                .shadow(color: QColor.ink.opacity(0.14), radius: 12, x: 0, y: 8)
        }
    }
}

/// A number that counts up from zero when it appears, easing out over 0.9 seconds.
@MainActor
struct OnbCountUp: View {
    private let target: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double = 0

    init(_ target: Int) {
        self.target = target
    }

    var body: some View {
        OnbCountingText(value: shown)
            .onAppear {
                guard !reduceMotion else {
                    shown = Double(target)
                    return
                }
                withAnimation(.easeOut(duration: 0.9).delay(0.2)) { shown = Double(target) }
            }
            .accessibilityLabel("\(target)")
    }
}

/// Text whose number SwiftUI interpolates frame by frame.
private struct OnbCountingText: View, Animatable {
    var value: Double

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text("\(Int(value.rounded()))")
            .monospacedDigit()
    }
}

/// A thin progress bar on the sky with no motion of its own, so its owner sets the pace.
@MainActor
struct OnbFillBar: View {
    private let value: Double
    private let fill: Color

    private static let height: CGFloat = 6
    private static let trackOpacity = 0.45

    init(value: Double, fill: Color) {
        self.value = value
        self.fill = fill
    }

    private var clamped: Double { min(max(value, 0), 1) }

    var body: some View {
        Capsule(style: .continuous)
            .fill(Color.white.opacity(Self.trackOpacity))
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(fill)
                    .scaleEffect(x: clamped, y: 1, anchor: .leading)
            }
            .clipShape(Capsule(style: .continuous))
            .frame(height: Self.height)
            .accessibilityElement(children: .ignore)
            .accessibilityValue("\(Int((clamped * 100).rounded())) percent")
    }
}
