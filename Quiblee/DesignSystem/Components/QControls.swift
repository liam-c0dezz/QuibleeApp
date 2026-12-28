import SwiftUI

// Chip, progress bar, segmented control and number ticker.

/// Selectable pill chip. A selected chip takes the sky-blue gradient; text is ink either way.
/// `tint` is kept so older call sites still read; every selected chip now looks the same.
public struct QChip: View {
    private let title: String
    private let icon: QIcon?
    private let isSelected: Bool
    private let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        _ title: String,
        icon: QIcon? = nil,
        tint: Color = QColor.blueLight,
        isSelected: Bool,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: QSpace.xs) {
                if let icon {
                    QIconView(icon, size: 17)
                        .accessibilityHidden(true)
                }
                Text(title)
            }
            .qText(.bodyStrong, color: isSelected ? QColor.ink : QColor.textSecondary)
            .padding(.horizontal, QSpace.m)
            .frame(minHeight: 44)
            .background {
                Capsule(style: .continuous)
                    .fill(isSelected ? QGradient.blue : QGradient.card)
                    .shadow(color: QColor.ink.opacity(0.16), radius: 8, x: 0, y: 4)
            }
        }
        .buttonStyle(QPressableStyle(haptic: .select, pressedScale: 0.93))
        .qSquash(trigger: isSelected, intensity: 0.6)
        .animation(QMotion.reduced(QMotion.bouncy, reduceMotion: reduceMotion), value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Filled progress bar. The fill travels by offset inside a clipped capsule, never by width.
/// The two brand tints are painted with their gradients; any other tint is painted flat.
/// The track is a pale blue, so it shows on a white card and on a sky.
public struct QProgressBar: View {
    private let value: Double
    private let tint: Color
    private let height: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(value: Double, tint: Color = QColor.blue, height: CGFloat = 10) {
        self.value = value
        self.tint = tint
        self.height = height
    }

    private var clamped: Double { min(max(value, 0), 1) }

    private var fill: AnyShapeStyle {
        if tint == QColor.bright { return AnyShapeStyle(QGradient.bright) }
        if tint == QColor.blue { return AnyShapeStyle(QGradient.blue) }
        return AnyShapeStyle(tint)
    }

    public var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule(style: .continuous).fill(QColor.slabRaised)
                Capsule(style: .continuous)
                    .fill(fill)
                    .frame(width: width)
                    .offset(x: -width * (1 - CGFloat(clamped)))
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.22))
                    .frame(width: width, height: height * 0.3)
                    .offset(x: -width * (1 - CGFloat(clamped)) + height * 0.5, y: -height * 0.18)
                    .opacity(clamped > 0.05 ? 1 : 0)
            }
            .clipShape(Capsule(style: .continuous))
        }
        .frame(height: height)
        .animation(QMotion.reduced(QMotion.heavy, reduceMotion: reduceMotion), value: clamped)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((clamped * 100).rounded())) percent")
    }
}

/// Segmented control: a pale blue track whose white selection capsule slides between options.
/// Text is ink, so it reads on a frosted card and on a light sky.
public struct QSegmented: View {
    private let options: [String]
    @Binding private var selection: Int
    @Namespace private var namespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ options: [String], selection: Binding<Int>) {
        self.options = options
        self._selection = selection
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { index, title in
                segment(index: index, title: title)
            }
        }
        .padding(QSpace.xs)
        .background(Capsule(style: .continuous).fill(QColor.groundDeep.opacity(0.6)))
    }

    private func segment(index: Int, title: String) -> some View {
        let isSelected = index == selection
        return Button {
            guard index != selection else { return }
            withAnimation(QMotion.reduced(QMotion.spring, reduceMotion: reduceMotion)) {
                selection = index
            }
            QHaptics.shared.play(.rigid)
        } label: {
            Text(title)
                .qText(.bodyStrong, color: isSelected ? QColor.ink : QColor.textSecondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .padding(.vertical, QSpace.s + 4)
                .background {
                    if isSelected {
                        Capsule(style: .continuous)
                            .fill(QGradient.white)
                            .shadow(color: QColor.ink.opacity(0.14), radius: 4, x: 0, y: 2)
                            .matchedGeometryEffect(id: "selection", in: namespace)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Integer that rolls digit by digit when it changes, with an optional tick haptic.
public struct QNumberTicker: View {
    private let value: Int
    private let style: QTextStyle
    private let color: Color?
    private let prefix: String
    private let suffix: String
    private let haptic: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        _ value: Int,
        style: QTextStyle = .numeral,
        color: Color? = nil,
        prefix: String = "",
        suffix: String = "",
        haptic: Bool = true
    ) {
        self.value = value
        self.style = style
        self.color = color
        self.prefix = prefix
        self.suffix = suffix
        self.haptic = haptic
    }

    public var body: some View {
        Text("\(prefix)\(value)\(suffix)")
            .monospacedDigit()
            .qText(style, color: color)
            .contentTransition(.numericText(value: Double(value)))
            .animation(QMotion.reduced(QMotion.spring, reduceMotion: reduceMotion), value: value)
            .onChange(of: value) { _, _ in
                if haptic { QHaptics.shared.play(.quizTick) }
            }
    }
}
