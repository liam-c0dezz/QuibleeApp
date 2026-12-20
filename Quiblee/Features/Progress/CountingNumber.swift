import SwiftUI

/// A whole number that counts through every value on its way to a new one, instead of jumping.
///
/// SwiftUI interpolates `animatableData` while an animation runs, so the text shows each
/// number in between. The caller picks the animation (`.animation(_:value:)` or
/// `withAnimation`); without one the new value simply appears.
struct CountingNumber: View, Animatable {
    var value: Double
    var style: QTextStyle = .numeral
    var color: Color = QColor.textPrimary
    var suffix: String = ""

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text("\(Int(value.rounded()))\(suffix)")
            .monospacedDigit()
            .qText(style, color: color)
    }
}

/// A number that counts up from zero when it first appears, and counts to any later value.
/// With Reduce Motion on it shows the value straight away.
struct CountUpNumber: View {
    let target: Int
    var style: QTextStyle = .numeral
    var color: Color = QColor.textPrimary
    var suffix: String = ""
    var delay: Double = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0.0

    private static let seconds = 0.9

    var body: some View {
        CountingNumber(value: shown, style: style, color: color, suffix: suffix)
            .onAppear { count(to: target, after: delay) }
            .onChange(of: target) { _, value in count(to: value, after: 0) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(target)\(suffix)")
    }

    private func count(to value: Int, after seconds: Double) {
        guard !reduceMotion else {
            shown = Double(value)
            return
        }
        withAnimation(.easeOut(duration: Self.seconds).delay(seconds)) {
            shown = Double(value)
        }
    }
}
