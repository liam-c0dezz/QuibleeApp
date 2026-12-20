import SwiftUI

/// The open-source notice the app must carry.
///
/// In plain logic: one library is used, Heroicons, for every icon. Its licence (MIT) asks
/// that the copyright notice and the licence text travel with the app, so both are shown
/// here in full. The words are copied from `docs/THIRD_PARTY.md`; lines are joined so each
/// paragraph wraps to the width of the phone.
struct AcknowledgementsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: QSpace.l) {
                HStack {
                    Text("Acknowledgements").qText(.label, color: QColor.textSecondary)
                    Spacer()
                    ScreenCircleButton(icon: .xMark, label: "Close") { dismiss() }
                }
                SettingsCard(label: "Icons", index: 1) {
                    Text(ThirdPartyNotice.name).qText(.bodyStrong, color: QColor.textPrimary)
                    Text(ThirdPartyNotice.usedFor)
                        .qText(.caption, color: QColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(ThirdPartyNotice.source)
                        .qText(.caption, color: QColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                SettingsCard(label: "Licence", index: 2) {
                    Text(ThirdPartyNotice.licence)
                        .qText(.caption, color: QColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
            .padding(.horizontal, QSpace.margin)
            .padding(.top, QSpace.l)
            .padding(.bottom, QSpace.xxl)
        }
        .scrollIndicators(.hidden)
        .background(QGround())
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(QRadius.card)
        .presentationBackground(QGradient.ground)
    }
}

/// The third-party material in the app and the notice that ships with it.
private enum ThirdPartyNotice {
    static let name = "Heroicons, 24px solid"
    static let usedFor = "Used for every icon in the app: arrows, chevrons, check, close, plus, minus, "
        + "bell, share, settings, lock, play and the others."
    static let source = "github.com/tailwindlabs/heroicons. MIT licence."

    static let licence = """
    MIT License

    Copyright (c) Tailwind Labs, Inc.

    Permission is hereby granted, free of charge, to any person obtaining a copy \
    of this software and associated documentation files (the "Software"), to deal \
    in the Software without restriction, including without limitation the rights \
    to use, copy, modify, merge, publish, distribute, sublicense, and/or sell \
    copies of the Software, and to permit persons to whom the Software is \
    furnished to do so, subject to the following conditions:

    The above copyright notice and this permission notice shall be included in all \
    copies or substantial portions of the Software.

    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR \
    IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, \
    FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE \
    AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER \
    LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, \
    OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE \
    SOFTWARE.
    """
}
