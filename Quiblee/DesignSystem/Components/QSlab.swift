import SwiftUI

/// Tone of a card. Every tone is light, so text on a card is always ink.
public enum QSlabTone: Equatable {
    case slab
    case raised
    case deep
    case bone
    case pigment(Color)

    public var fill: Color {
        switch self {
        case .slab: return QColor.slab
        case .raised: return QColor.slabRaised
        case .deep: return QColor.groundDeep
        case .bone: return QColor.white
        case .pigment(let color): return color
        }
    }

    /// A slightly deeper tone of the surface. Kept for older call sites.
    public var block: Color {
        switch self {
        case .slab, .raised, .deep: return QColor.groundDeep
        case .bone, .pigment: return QColor.mist
        }
    }

    /// The gradient the surface is painted with.
    public var gradient: LinearGradient {
        switch self {
        case .slab, .raised: return QGradient.card
        case .deep:
            return LinearGradient(
                colors: [QColor.slab, QColor.groundDeep], startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .bone: return QGradient.white
        case .pigment(let color):
            return LinearGradient(
                colors: [color, color.opacity(0.78)], startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
    }

    public var isLight: Bool {
        switch self {
        case .slab, .raised, .deep, .bone, .pigment: return true
        }
    }
}

/// Paints a card: a gradient surface on a soft shadow. `offset` nudges the card for touch
/// feedback. `grain` is kept so older call sites still read, and does nothing.
private struct QSlabBackgroundModifier: ViewModifier {
    let tone: QSlabTone
    let radius: CGFloat
    let offset: CGSize
    let grain: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return content
            .environment(\.qSurfaceIsLight, tone.isLight)
            .background {
                shape
                    .fill(tone.gradient)
                    .shadow(color: QColor.ink.opacity(0.14), radius: 16, x: 0, y: 10)
            }
            .offset(offset)
    }
}

public extension View {
    /// Places the view on a gradient card with a soft shadow.
    func qSlabBackground(
        _ tone: QSlabTone = .slab,
        radius: CGFloat = QRadius.slab,
        offset: CGSize = QOffset.rest,
        grain: Bool = true
    ) -> some View {
        modifier(QSlabBackgroundModifier(tone: tone, radius: radius, offset: offset, grain: grain))
    }
}

/// The card container. Content is leading-aligned with even padding.
public struct QSlab<Content: View>: View {
    private let tone: QSlabTone
    private let radius: CGFloat
    private let offset: CGSize
    private let padding: EdgeInsets
    private let grain: Bool
    private let content: Content

    public init(
        tone: QSlabTone = .slab,
        radius: CGFloat = QRadius.slab,
        offset: CGSize = QOffset.rest,
        padding: EdgeInsets = QSpace.plinth,
        grain: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.tone = tone
        self.radius = radius
        self.offset = offset
        self.padding = padding
        self.grain = grain
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .qSlabBackground(tone, radius: radius, offset: offset, grain: grain)
    }
}
