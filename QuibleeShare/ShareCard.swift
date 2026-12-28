import SwiftUI
import QuibleeCore

/// The card that rises inside the iOS share sheet when someone shares a reel to Quiblee:
/// a white card with ink text over an ink scrim. The only picture is the "send" illustration
/// on the saved stage (`QArtView`); nothing is drawn in code and there is no mascot.
///
/// In plain logic:
/// - reading: a moment while the shared text is read.
/// - ready: a line says the reel was found; one drag says how much it matters; an optional note; Save it.
/// - saved: "Saved as a cloud", then the sheet closes by itself (~1.2s).
/// - failed: a plain message and a close button.
/// Tapping the dimmed area above the card closes the sheet.
@MainActor
struct ShareCard: View {
    @Bindable private var model: ShareModel
    private let onClose: () -> Void

    init(model: ShareModel, onClose: @escaping () -> Void) {
        self._model = Bindable(model)
        self.onClose = onClose
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var risen = false
    @State private var saveTaps = 0
    @State private var closing = false
    @FocusState private var noteFocused: Bool

    private static let pullWords = ["A flicker", "A little", "Quite a bit", "A lot", "Could not look away"]
    private static let maxNote = 140
    private static let scrimOpacity = 0.35
    private static let artSize: CGFloat = 72

    var body: some View {
        ZStack(alignment: .bottom) {
            QColor.ink.opacity(risen ? Self.scrimOpacity : 0)
                .ignoresSafeArea()
                .onTapGesture { close() }
                .accessibilityLabel("Close")
                .accessibilityAddTraits(.isButton)
            if risen {
                card
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom))
            }
        }
        .qAnimation(QMotion.heavy, value: risen, reduceMotion: reduceMotion)
        .onAppear { risen = true }
        .onChange(of: model.stage) { _, stage in react(to: stage) }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: QSpace.l) {
            switch model.stage {
            case .reading:
                reading.transition(.opacity)
            case .ready(let link):
                ready(link).transition(.opacity.combined(with: .offset(y: 12)))
            case .saved(let link):
                savedCard(link).transition(.opacity.combined(with: .scale(scale: 0.96)))
            case .failed(let message):
                failed(message).transition(.opacity)
            }
        }
        .padding(EdgeInsets(top: QSpace.l, leading: QSpace.l, bottom: QSpace.xl, trailing: QSpace.l))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: QRadius.card, topTrailingRadius: QRadius.card, style: .continuous)
                .fill(QGradient.white)
                .shadow(color: QColor.ink.opacity(0.2), radius: 18, x: 0, y: -6)
                .ignoresSafeArea(edges: .bottom)
        )
        .qAnimation(QMotion.spring, value: model.stage, reduceMotion: reduceMotion)
    }

    // MARK: Stages

    private var reading: some View {
        Text("Reading the link.")
            .qText(.bodyStrong, color: QColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }

    private func ready(_ link: ParsedReelLink) -> some View {
        VStack(alignment: .leading, spacing: QSpace.l) {
            HStack(alignment: .center) {
                Text(link.platform.displayName.uppercased())
                    .qText(.label, color: QColor.ink)
                    .padding(.horizontal, QSpace.m)
                    .padding(.vertical, QSpace.xs)
                    .background(Capsule(style: .continuous).fill(QGradient.blue))
                    .qStampIn(trigger: link.platform, haptic: true)
                Spacer()
                Button("Cancel") { close() }
                    .qText(.bodyStrong, color: QColor.textSecondary)
                    .qPressable(haptic: .soft)
            }
            Text("Found it. Ready to save.")
                .qText(.bodyStrong, color: QColor.textSecondary)
                .qBlurIn(index: 0)
            VStack(alignment: .leading, spacing: QSpace.s) {
                Text("How much does this matter?")
                    .qText(.title, color: QColor.textPrimary)
                    .qBlurIn(index: 1)
                QSlider("How much does this matter", value: $model.importanceHint, in: 0...100, steps: 4, tint: QColor.blue)
                    .qRiseFromGround(index: 2)
                Text(pullWord)
                    .qText(.bodyStrong, color: QColor.textPrimary)
                    .qSlideSwap(pullWord, from: .bottom)
                    .qHaptic(.select, trigger: pullWord)
            }
            TextField("", text: $model.note, prompt: Text("What is it about? (optional)").foregroundColor(QColor.textMuted), axis: .vertical)
                .font(QType.body)
                .foregroundStyle(QColor.textPrimary)
                .tint(QColor.blueDeep)
                .lineLimit(1...2)
                .focused($noteFocused)
                .padding(QSpace.m)
                .background(RoundedRectangle(cornerRadius: QRadius.slab, style: .continuous).fill(QColor.slabRaised))
                .scaleEffect(noteFocused && !reduceMotion ? 1.01 : 1, anchor: .leading)
                .qAnimation(QMotion.snap, value: noteFocused, reduceMotion: reduceMotion)
                .qRiseFromGround(index: 3)
                .onChange(of: model.note) { _, value in
                    if value.count > Self.maxNote { model.note = String(value.prefix(Self.maxNote)) }
                }
                .accessibilityLabel("What the reel is about, optional")
            QPillButton("Save it", icon: .arrowRight, style: .primary, haptic: nil) {
                saveTaps += 1
                noteFocused = false
                model.save()
            }
            .qSquash(trigger: saveTaps, intensity: 0.6)
            .qPopIn(delay: 0.2)
        }
    }

    private func savedCard(_ link: ParsedReelLink) -> some View {
        HStack(alignment: .center, spacing: QSpace.l) {
            VStack(alignment: .leading, spacing: QSpace.s) {
                Text("Saved as a cloud")
                    .qText(.title, color: QColor.textPrimary)
                    .qStampIn(trigger: link.url, haptic: false)
                Text("Open Quiblee to give it a plan.")
                    .qText(.body, color: QColor.textSecondary)
                    .qBlurIn(index: 1)
            }
            Spacer(minLength: 0)
            QArtView(.send, size: Self.artSize)
        }
        .padding(.vertical, QSpace.m)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Saved as a cloud. Open Quiblee to give it a plan.")
    }

    private func failed(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: QSpace.l) {
            Text(message)
                .qText(.bodyStrong, color: QColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .qShake(trigger: message)
            QPillButton("Close", style: .secondary, haptic: .tap) { close() }
        }
    }

    // MARK: Behaviour

    private var pullWord: String {
        let index = min(max(Int((model.importanceHint / 25).rounded()), 0), Self.pullWords.count - 1)
        return Self.pullWords[index]
    }

    private func react(to stage: ShareStage) {
        switch stage {
        case .saved:
            QHaptics.shared.play(.reelSaved)
            Task {
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                close()
            }
        case .failed:
            QHaptics.shared.play(.error)
        case .reading, .ready:
            break
        }
    }

    private func close() {
        guard !closing else { return }
        closing = true
        qWithAnimation(QMotion.snap, reduceMotion: reduceMotion) { risen = false }
        Task {
            try? await Task.sleep(nanoseconds: 220_000_000)
            onClose()
        }
    }
}
