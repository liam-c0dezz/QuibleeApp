import SwiftUI

/// The open-source notices the app must carry, on a clear sky with frosted cards.
///
/// In plain logic: two things in the app were made by others. Every icon is from Heroicons
/// (Tailwind Labs), and the illustrations (`QArt`) are pictures from the Fluent Emoji 3D set
/// (Microsoft). Both come under the MIT licence, which asks that the
/// copyright notice and the licence text travel with the app, so each is shown here in full.
/// The words are copied from `docs/THIRD_PARTY.md`; lines are joined so each paragraph wraps
/// to the width of the phone.
struct AcknowledgementsView: View {
    @Environment(\.dismiss) private var dismiss

    private static let sky = QSky.clear

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: QSpace.l) {
                HStack {
                    Text("Acknowledgements")
                        .qText(.title, color: Self.sky.onSky)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    QCircleButton(.xMark, label: "Close") { dismiss() }
                }
                ForEach(Array(ThirdPartyNotice.all.enumerated()), id: \.element.id) { index, notice in
                    noticeCards(notice, index: index * 2 + 1)
                }
            }
            .padding(.horizontal, QSpace.margin)
            .padding(.top, QSpace.l)
            .padding(.bottom, QSpace.xxl)
        }
        .scrollIndicators(.hidden)
        .qSky(Self.sky, clouds: 3)
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(QRadius.card)
        .presentationBackground(Self.sky.gradient)
    }

    /// What it is and where it is from, then its licence in full.
    @ViewBuilder
    private func noticeCards(_ notice: ThirdPartyNotice, index: Int) -> some View {
        SettingsCard(label: notice.kind, index: index) {
            Text(notice.name).qText(.bodyStrong, color: QColor.textPrimary)
            Text(notice.usedFor)
                .qText(.caption, color: QColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(notice.source)
                .qText(.caption, color: QColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        SettingsCard(label: "\(notice.shortName) licence", index: index + 1) {
            Text(notice.licence)
                .qText(.caption, color: QColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
    }
}

/// One piece of third-party material in the app and the notice that ships with it.
private struct ThirdPartyNotice: Identifiable {
    let kind: String
    let shortName: String
    let name: String
    let usedFor: String
    let source: String
    let copyright: String

    var id: String { shortName }

    /// The MIT licence under this notice's own copyright line.
    var licence: String { "MIT License\n\n\(copyright)\n\n\(Self.mitTerms)" }

    static let all = [heroicons, fluentEmoji]

    static let heroicons = ThirdPartyNotice(
        kind: "Icons",
        shortName: "Heroicons",
        name: "Heroicons, 24px solid",
        usedFor: "Used for every icon in the app: arrows, chevrons, check, close, plus, minus, "
            + "bell, share, settings, lock, play and the others.",
        source: "github.com/tailwindlabs/heroicons. MIT licence.",
        copyright: "Copyright (c) Tailwind Labs, Inc."
    )

    static let fluentEmoji = ThirdPartyNotice(
        kind: "Illustrations",
        shortName: "Fluent Emoji",
        name: "Fluent Emoji, 3D style",
        usedFor: "Used for the illustrations in the app: the umbrella, rainbow, hourglass, compass, "
            + "clock, link, paper plane, reels and sun behind a cloud.",
        source: "github.com/microsoft/fluentui-emoji. MIT licence.",
        copyright: "Copyright (c) Microsoft Corporation."
    )

    private static let mitTerms = """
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
