import SwiftUI

/// A frosted white settings card with ink text and an optional small label above its
/// content. Cards are separated by even space, never by lines.
struct SettingsCard<Content: View>: View {
    var label: String?
    let index: Int
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: QSpace.m) {
            if let label {
                Text(label).qText(.label, color: QColor.textSecondary)
            }
            content()
        }
        .padding(QSpace.plinth)
        .frame(maxWidth: .infinity, alignment: .leading)
        .qSlabBackground(.slab)
        .qAppear(index: index)
    }
}

/// A switch with a title and a smaller line under it.
struct SettingsToggleRow: View {
    let title: String
    let detail: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).qText(.bodyStrong, color: QColor.textPrimary)
                Text(detail)
                    .qText(.caption, color: QColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .toggleStyle(QToggleStyle())
    }
}

/// A tappable row with a title, an optional smaller line, and a trailing icon.
struct SettingsRow: View {
    let title: String
    var detail: String?
    var icon: QIcon = .chevronRight
    let action: () -> Void

    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: QSpace.m) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).qText(.bodyStrong, color: QColor.textPrimary)
                    if let detail {
                        Text(detail)
                            .qText(.caption, color: QColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: QSpace.s)
                QIconView(icon, size: 20)
                    .foregroundStyle(QColor.textSecondary)
                    .qWobble(trigger: taps, angle: 10)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(QPressableStyle(haptic: .tap))
        .accessibilityLabel(title)
    }
}
