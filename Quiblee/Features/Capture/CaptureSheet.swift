import SwiftUI
import QuibleeCore

/// Add a reel by pasting its link and one line about it. A sheet on a clear sky: the link
/// picture floats at the top, the two fields are white cards with ink text, and the save
/// button is the ink main button. No mascot.
///
/// In plain logic:
/// 1. Paste (system paste button, no clipboard prompt) or type the link. It is checked live
///    with `PastedLink.validate`: a line says which platform was found, or why it was refused.
/// 2. One line, "What is it about": Quiblee cannot watch the video, so the plan is written
///    from this line and the answers.
/// 3. "Save as a cloud": `AppState.savePastedLink` saves it (free, with or without a pass).
///    A refusal shows its message with a warning haptic and saves nothing. On success the sheet
///    closes and `onSaved` tells the map, which lands the reel and then asks for its plan.
/// 4. Sharing straight from Instagram, TikTok or YouTube is explained below, folded.
@MainActor
struct CaptureSheet: View {
    private let onSaved: (Reel) -> Void

    init(onSaved: @escaping (Reel) -> Void = { _ in }) {
        self.onSaved = onSaved
    }

    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var text = ""
    @State private var note = ""
    @State private var refusal: String?
    @State private var nudges = 0
    @State private var showHowTo = false
    @FocusState private var focus: Field?

    private enum Field { case link, note }
    private static let maxNote = 80
    private static let minNote = 3
    private static let fieldRadius: CGFloat = 16
    private static let artSize: CGFloat = 96
    private static let sky = QSky.clear

    private var validation: Result<ParsedReelLink, PastedLinkError> { PastedLink.validate(text) }
    private var hasText: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var trimmedNote: String { note.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var found: ParsedReelLink? {
        if case .success(let link) = validation { return link }
        return nil
    }

    private var isReady: Bool { found != nil && trimmedNote.count >= Self.minNote }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: QSpace.l) {
                header
                    .qAppear(index: 0)
                linkSection
                    .qAppear(index: 1)
                noteSection
                    .qAppear(index: 2)
                saveButton
                    .qAppear(index: 3)
                howTo
                    .qAppear(index: 4)
            }
            .padding(.horizontal, QSpace.margin)
            .padding(.top, QSpace.l)
            .padding(.bottom, QSpace.xl)
            .animation(QMotion.reduced(QMotion.bouncy, reduceMotion: reduceMotion), value: found?.platform)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .qSky(Self.sky, clouds: 3)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        .presentationBackground(Self.sky.gradient)
        .onAppear { focus = .link }
    }

    // MARK: Pieces

    private var header: some View {
        VStack(alignment: .leading, spacing: QSpace.s) {
            HStack(alignment: .top) {
                QArtView(.link, size: Self.artSize)
                Spacer()
                QCircleButton(.xMark, label: "Close") { dismiss() }
            }
            Text("Add a reel")
                .qText(.title, color: Self.sky.onSky)
                .accessibilityAddTraits(.isHeader)
            Text("Saving is free. Each reel you save becomes a cloud on your sky.")
                .qText(.body, color: Self.sky.onSky.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var fieldCard: some View {
        RoundedRectangle(cornerRadius: Self.fieldRadius, style: .continuous)
            .fill(QGradient.white)
            .shadow(color: QColor.ink.opacity(0.12), radius: 10, x: 0, y: 5)
    }

    private var linkSection: some View {
        VStack(alignment: .leading, spacing: QSpace.s) {
            Text("Reel link").qText(.label, color: QColor.textSecondary)
            linkField
                .qShake(trigger: nudges)
            Text(linkLine)
                .qText(.caption, color: found != nil ? QColor.textPrimary : QColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
                .animation(QMotion.reduced(QMotion.spring, reduceMotion: reduceMotion), value: linkLine)
                .accessibilityLabel("Link status: \(linkLine)")
        }
    }

    /// The link field with the system paste button, which never shows the clipboard prompt.
    private var linkField: some View {
        HStack(spacing: QSpace.s) {
            TextField("", text: $text, prompt: Text("instagram.com/reel/...").foregroundColor(QColor.textMuted))
                .font(QType.body)
                .foregroundStyle(QColor.textPrimary)
                .tint(QColor.blueDeep)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .submitLabel(.next)
                .focused($focus, equals: .link)
                .onSubmit { focus = .note }
                .accessibilityLabel("Reel link")
            PasteButton(payloadType: String.self) { strings in
                let pasted = strings.first ?? ""
                Task { @MainActor in
                    text = String(pasted.prefix(PastedLink.maxLength))
                    QHaptics.shared.play(.select)
                }
            }
            .labelStyle(.titleOnly)
            .buttonBorderShape(.capsule)
            .tint(QColor.ink)
        }
        .padding(16)
        .background { fieldCard }
        .onChange(of: text) { _, value in
            if value.count > PastedLink.maxLength { text = String(value.prefix(PastedLink.maxLength)) }
            refusal = nil
        }
    }

    private var linkLine: String {
        if let refusal { return refusal }
        switch validation {
        case .success(let link): return "\(link.platform.displayName) reel found."
        case .failure(let error): return hasText ? error.message : "Instagram, TikTok or YouTube Shorts."
        }
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: QSpace.s) {
            Text("What is it about").qText(.label, color: QColor.textSecondary)
            TextField("", text: $note, prompt: Text("the hip stretch at 0:20").foregroundColor(QColor.textMuted))
                .font(QType.body)
                .foregroundStyle(QColor.textPrimary)
                .tint(QColor.blueDeep)
                .submitLabel(.done)
                .focused($focus, equals: .note)
                .onSubmit(save)
                .padding(16)
                .background { fieldCard }
                .accessibilityLabel("What the reel is about")
                .onChange(of: note) { _, value in
                    if value.count > Self.maxNote { note = String(value.prefix(Self.maxNote)) }
                    refusal = nil
                }
            Text("Quiblee cannot watch the video, so the plan is written from this line and your answers.")
                .qText(.caption, color: QColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var saveButton: some View {
        QPillButton("Save as a cloud", icon: .arrowRight, style: .primary, haptic: nil, action: save)
            .opacity(isReady ? 1 : 0.5)
            .accessibilityHint(isReady ? "Saves the reel to your sky" : "Paste a reel link and say what it is about first")
    }

    private var howTo: some View {
        VStack(alignment: .leading, spacing: QSpace.m) {
            Button {
                QHaptics.shared.play(.navigate)
                qWithAnimation(QMotion.heavy, reduceMotion: reduceMotion) { showHowTo.toggle() }
            } label: {
                HStack {
                    Text("Faster: share straight from the app").qText(.bodyStrong, color: QColor.textPrimary)
                    Spacer()
                    QIconView(.chevronDown, size: 16)
                        .foregroundStyle(QColor.textSecondary)
                        .rotationEffect(.degrees(showHowTo ? 180 : 0))
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(QPressableStyle(haptic: nil))
            .accessibilityLabel(showHowTo ? "Hide how to share" : "Show how to share from Instagram, TikTok or YouTube")
            if showHowTo {
                ShareHowTo()
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
        }
    }

    // MARK: Saving

    private func save() {
        if case .failure(let error) = validation {
            refuse(error.message, focusOn: .link)
            return
        }
        guard trimmedNote.count >= Self.minNote else {
            refuse("Add a few words about what is in it.", focusOn: .note)
            return
        }
        switch app.savePastedLink(text, note: trimmedNote) {
        case .failure(let error):
            refuse(error.message, focusOn: .link)
        case .success(let reel):
            focus = nil
            onSaved(reel)
            dismiss()
        }
    }

    private func refuse(_ message: String, focusOn field: Field) {
        refusal = message
        nudges += 1
        focus = field
        QHaptics.shared.play(.warning)
    }
}
