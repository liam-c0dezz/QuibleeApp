import SwiftUI
import QuibleeCore

/// The space today's drops float in.
///
/// In plain logic:
/// - Each drop has a resting place: left and right in turn, stepping down the field.
/// - A drop bobs around wherever it is. Dragging moves it; letting go flings it the way it
///   was moving, and it stays where it comes to rest. It can never leave the field.
/// - Each time `gusts` changes, every drop is pushed somewhere new.
/// - With more drops than fit, the field grows and scrolls (drag between the drops).
@MainActor
struct DriftField: View {
    let items: [AgendaItem]
    let gusts: Int
    let caption: (AgendaItem) -> String
    let onCheck: (AgendaItem) -> Void
    let onOpenStep: (AgendaItem) -> Void
    let onOpenReel: (AgendaItem) -> Void

    private static let cardHeight: CGFloat = 108
    private static let rowStep: CGFloat = 86
    private static let widthShare: CGFloat = 0.62
    private static let maxCardWidth: CGFloat = 270

    var body: some View {
        GeometryReader { proxy in
            let card = CGSize(
                width: min(proxy.size.width * Self.widthShare, Self.maxCardWidth), height: Self.cardHeight
            )
            let needed = CGFloat(max(items.count - 1, 0)) * Self.rowStep + Self.cardHeight + 16
            let field = CGSize(width: proxy.size.width, height: max(proxy.size.height, needed))
            ScrollView {
                ZStack(alignment: .topLeading) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        DriftCard(
                            item: item, caption: caption(item), index: index,
                            home: Self.home(index: index, card: card, field: field),
                            size: card, field: field, gusts: gusts,
                            onCheck: { onCheck(item) },
                            onOpenStep: { onOpenStep(item) },
                            onOpenReel: { onOpenReel(item) }
                        )
                    }
                }
                .frame(width: field.width, height: field.height, alignment: .topLeading)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .scrollDisabled(needed <= proxy.size.height)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Today's drops")
    }

    /// Top-left corner of a drop's resting place.
    private static func home(index: Int, card: CGSize, field: CGSize) -> CGPoint {
        let x = index % 2 == 0 ? 0 : field.width - card.width
        return CGPoint(x: x, y: 8 + CGFloat(index) * rowStep)
    }
}

/// One floating drop: the reel it came from, the step, when, a round check and an arrow.
@MainActor
private struct DriftCard: View {
    let item: AgendaItem
    let caption: String
    let index: Int
    let home: CGPoint
    let size: CGSize
    let field: CGSize
    let gusts: Int
    let onCheck: () -> Void
    let onOpenStep: () -> Void
    let onOpenReel: () -> Void

    @State private var moved = CGSize.zero
    @State private var dragStart: CGSize?
    @State private var checks = 0

    private static let radius: CGFloat = 24
    private static let gustPush: ClosedRange<CGFloat> = 40...130

    var body: some View {
        HStack(alignment: .top, spacing: QSpace.s) {
            checkButton
            words
            reelButton
        }
        .padding(.leading, 8)
        .padding(.trailing, 4)
        .padding(.vertical, 8)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background {
            RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                .fill(item.isDone ? QGradient.bright : QGradient.card)
                .shadow(color: QColor.ink.opacity(dragStart == nil ? 0.18 : 0.3), radius: 14, x: 0, y: 8)
        }
        .contentShape(RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
        .onTapGesture(perform: onOpenStep)
        .qSquash(trigger: checks, intensity: 0.5)
        .scaleEffect(dragStart == nil ? 1 : 1.05)
        .qFloat(amplitude: 5, period: 3.4 + Double(index % 3) * 0.8)
        .offset(x: home.x + moved.width, y: home.y + moved.height)
        .zIndex(dragStart == nil ? 0 : 1)
        .gesture(drag)
        .onChange(of: gusts) { _, _ in blow() }
        .onChange(of: field) { _, _ in moved = clamped(moved) }
        .animation(QMotion.bouncy, value: item.isDone)
    }

    private var checkButton: some View {
        Button {
            checks += 1
            onCheck()
        } label: {
            Circle()
                .fill(item.isDone ? QColor.ink : QColor.mist.opacity(0.45))
                .frame(width: 30, height: 30)
                .overlay {
                    QIconView(.check, size: 16)
                        .foregroundStyle(QColor.white)
                        .opacity(item.isDone ? 1 : 0.55)
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(QPressableStyle(haptic: nil, pressedScale: 0.88))
        .accessibilityLabel(item.isDone ? "Done: \(item.step.title)" : "Mark done: \(item.step.title)")
        .accessibilityHint(item.isDone ? "Marks it not done" : "Marks it done")
        .accessibilityAddTraits(item.isDone ? .isSelected : [])
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.planTitle)
                .qText(.label, color: QColor.ink.opacity(0.6))
                .lineLimit(1)
            Text(item.step.title)
                .qText(.bodyStrong, color: QColor.ink)
                .multilineTextAlignment(.leading)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Text(item.isDone ? "Done" : caption)
                .qText(.caption, color: QColor.ink.opacity(0.7))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.top, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Opens the drop with a timer")
        .accessibilityAction(.default, onOpenStep)
    }

    private var reelButton: some View {
        Button(action: onOpenReel) {
            QIconView(.chevronRight, size: 16)
                .foregroundStyle(QColor.ink.opacity(0.6))
                .frame(width: 36, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(QPressableStyle(haptic: .navigate, pressedScale: 0.9))
        .accessibilityLabel("Open the reel for \(item.step.title)")
    }

    // MARK: Dragging

    private var drag: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                if dragStart == nil {
                    dragStart = moved
                    QHaptics.shared.play(.nodePickUp)
                }
                let start = dragStart ?? moved
                moved = clamped(CGSize(
                    width: start.width + value.translation.width,
                    height: start.height + value.translation.height
                ))
            }
            .onEnded { value in
                let start = dragStart ?? moved
                dragStart = nil
                QHaptics.shared.play(.nodeDrop)
                let flung = clamped(CGSize(
                    width: start.width + value.predictedEndTranslation.width,
                    height: start.height + value.predictedEndTranslation.height
                ))
                withAnimation(QMotion.heavy) { moved = flung }
            }
    }

    /// A gust pushes the drop sideways and a little up or down.
    private func blow() {
        let side: CGFloat = Bool.random() ? 1 : -1
        let pushed = clamped(CGSize(
            width: moved.width + side * CGFloat.random(in: Self.gustPush),
            height: moved.height + CGFloat.random(in: -60...60)
        ))
        withAnimation(QMotion.heavy.delay(Double(index) * 0.04)) { moved = pushed }
    }

    /// Keeps the drop inside the field.
    private func clamped(_ offset: CGSize) -> CGSize {
        let maxX = max(field.width - size.width, 0)
        let maxY = max(field.height - size.height, 0)
        return CGSize(
            width: min(max(offset.width, -home.x), maxX - home.x),
            height: min(max(offset.height, -home.y), maxY - home.y)
        )
    }
}
