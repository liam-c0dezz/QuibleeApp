import SwiftUI

// Custom toggle and slider. Both keep native accessibility semantics.

/// Toggle style: a pill track with a round white knob that squashes as it travels.
/// Off is a pale blue track; on is ink (or the tint passed in), so the two states differ
/// clearly on a white card.
public struct QToggleStyle: ToggleStyle {
    public var tint: Color

    public init(tint: Color = QColor.blue) {
        self.tint = tint
    }

    public func makeBody(configuration: Configuration) -> some View {
        QToggleBody(configuration: configuration, tint: tint)
    }
}

private struct QToggleBody: View {
    let configuration: ToggleStyleConfiguration
    let tint: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let trackSize = CGSize(width: 62, height: 36)
    private let knobSize: CGFloat = 28

    var body: some View {
        HStack(spacing: QSpace.m) {
            configuration.label
                .qText(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
            track
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(QMotion.reduced(QMotion.bouncy, reduceMotion: reduceMotion)) {
                configuration.isOn.toggle()
            }
            QHaptics.shared.play(configuration.isOn ? .rigid : .soft)
        }
    }

    private var trackFill: AnyShapeStyle {
        tint == QColor.blue ? AnyShapeStyle(QColor.ink) : AnyShapeStyle(tint)
    }

    private var track: some View {
        let isOn = configuration.isOn
        let travel = (trackSize.width - knobSize) / 2 - 4
        return ZStack {
            Capsule(style: .continuous)
                .fill(isOn ? trackFill : AnyShapeStyle(QColor.groundDeep))
            Circle()
                .fill(QGradient.white)
                .frame(width: knobSize, height: knobSize)
                .shadow(color: QColor.ink.opacity(0.16), radius: 3, x: 0, y: 2)
                .offset(x: isOn ? travel : -travel)
                .qSquash(trigger: isOn, intensity: 0.7)
        }
        .frame(width: trackSize.width, height: trackSize.height)
        .accessibilityHidden(true)
    }
}

/// Convenience wrapper: `QToggle("Reminders", isOn: $isOn)`.
public struct QToggle: View {
    private let title: String
    @Binding private var isOn: Bool
    private let tint: Color

    public init(_ title: String, isOn: Binding<Bool>, tint: Color = QColor.blue) {
        self.title = title
        self._isOn = isOn
        self.tint = tint
    }

    public var body: some View {
        Toggle(title, isOn: $isOn)
            .toggleStyle(QToggleStyle(tint: tint))
    }
}

/// Chunky slider with optional detents. Each detent crossed fires a selection haptic.
/// The track is pale blue and the default fill a mid blue, so both show on a white card.
public struct QSlider: View {
    @Binding private var value: Double
    private let range: ClosedRange<Double>
    private let steps: Int?
    private let tint: Color
    private let label: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDragging = false

    private let trackHeight: CGFloat = 22
    private let knobSize: CGFloat = 36

    public init(
        _ label: String,
        value: Binding<Double>,
        in range: ClosedRange<Double> = 0...1,
        steps: Int? = nil,
        tint: Color = QColor.blue
    ) {
        self.label = label
        self._value = value
        self.range = range
        self.steps = steps
        self.tint = tint
    }

    private var fraction: Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return min(max((value - range.lowerBound) / span, 0), 1)
    }

    public var body: some View {
        GeometryReader { proxy in
            let usable = max(proxy.size.width - knobSize, 1)
            ZStack(alignment: .leading) {
                trackView(width: proxy.size.width)
                knob
                    .offset(x: usable * CGFloat(fraction))
            }
            .frame(height: knobSize)
            .contentShape(Rectangle())
            .gesture(dragGesture(usable: usable))
        }
        .frame(height: knobSize + 6)
        .animation(QMotion.reduced(QMotion.snap, reduceMotion: reduceMotion), value: fraction)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(String(format: "%.0f", value))
        .accessibilityAdjustableAction { direction in
            adjust(direction)
        }
    }

    private func trackView(width: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            Capsule(style: .continuous).fill(QColor.groundDeep.opacity(0.6))
            Capsule(style: .continuous)
                .fill(tint == QColor.blue ? QColor.blueLight : tint)
                .frame(width: width)
                .offset(x: -width * CGFloat(1 - fraction) + knobSize * CGFloat(1 - fraction))
            if let steps, steps > 1 {
                detentMarks(width: width, steps: steps)
            }
        }
        .frame(height: trackHeight)
        .clipShape(Capsule(style: .continuous))
    }

    private func detentMarks(width: CGFloat, steps: Int) -> some View {
        let usable = width - knobSize
        return ZStack(alignment: .leading) {
            ForEach(0...steps, id: \.self) { step in
                Circle()
                    .fill(QColor.ink.opacity(0.35))
                    .frame(width: 5, height: 5)
                    .offset(x: knobSize / 2 - 2.5 + usable * CGFloat(step) / CGFloat(steps))
            }
        }
    }

    private var knob: some View {
        Circle()
            .fill(QGradient.white)
            .frame(width: knobSize, height: knobSize)
            .shadow(color: QColor.ink.opacity(0.16), radius: isDragging ? 8 : 4, x: 0, y: isDragging ? 5 : 2)
            .scaleEffect(isDragging && !reduceMotion ? 1.12 : 1)
            .offset(y: isDragging && !reduceMotion ? -3 : 0)
            .animation(QMotion.reduced(QMotion.bouncy, reduceMotion: reduceMotion), value: isDragging)
    }

    private func dragGesture(usable: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { gesture in
                if !isDragging {
                    isDragging = true
                    QHaptics.shared.play(.heavy)
                }
                let raw = Double((gesture.location.x - knobSize / 2) / usable)
                setFraction(raw)
            }
            .onEnded { _ in
                isDragging = false
                QHaptics.shared.play(.soft)
            }
    }

    private func setFraction(_ raw: Double) {
        var next = min(max(raw, 0), 1)
        if let steps, steps > 0 {
            next = (next * Double(steps)).rounded() / Double(steps)
        }
        let newValue = range.lowerBound + next * (range.upperBound - range.lowerBound)
        guard newValue != value else { return }
        value = newValue
        if steps != nil { QHaptics.shared.play(.select) }
    }

    private func adjust(_ direction: AccessibilityAdjustmentDirection) {
        let increment = 1 / Double(steps ?? 10)
        switch direction {
        case .increment: setFraction(fraction + increment)
        case .decrement: setFraction(fraction - increment)
        @unknown default: break
        }
    }
}
