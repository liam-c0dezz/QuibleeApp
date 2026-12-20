import SwiftUI

extension QIconPart {
    /// This piece scaled to fit `rect`, centred, keeping the icon's proportions.
    func path(in rect: CGRect) -> Path {
        let box = CGFloat(QIcon.box)
        let scale = min(rect.width, rect.height) / box
        let originX = rect.midX - box * scale / 2
        let originY = rect.midY - box * scale / 2

        func point(_ index: Int) -> CGPoint {
            CGPoint(x: originX + CGFloat(values[index]) * scale, y: originY + CGFloat(values[index + 1]) * scale)
        }

        var path = Path()
        var index = 0
        for op in ops {
            switch op {
            case "m":
                guard index + 1 < values.count else { return path }
                path.move(to: point(index))
                index += 2
            case "l":
                guard index + 1 < values.count else { return path }
                path.addLine(to: point(index))
                index += 2
            case "c":
                guard index + 5 < values.count else { return path }
                path.addCurve(to: point(index + 4), control1: point(index), control2: point(index + 2))
                index += 6
            default:
                path.closeSubpath()
            }
        }
        return path
    }
}

/// An icon's outline as a shape, for masks, silhouettes and drawing on a canvas.
/// `part` picks one piece of a multi-part icon; nil joins them all.
public struct QIconShape: Shape {
    private let icon: QIcon
    private let part: Int?

    public init(_ icon: QIcon, part: Int? = nil) {
        self.icon = icon
        self.part = part
    }

    public func path(in rect: CGRect) -> Path {
        let parts = icon.parts
        if let part {
            guard parts.indices.contains(part) else { return Path() }
            return parts[part].path(in: rect)
        }
        var joined = Path()
        for piece in parts {
            joined.addPath(piece.path(in: rect))
        }
        return joined
    }
}

/// Draws one library icon. It takes its colour from `foregroundStyle`, like text does, and
/// grows with the person's text size.
public struct QIconView: View {
    private let icon: QIcon
    private let size: CGFloat
    @ScaledMetric private var textScale: CGFloat = 1

    public init(_ icon: QIcon, size: CGFloat = 20) {
        self.icon = icon
        self.size = size
    }

    public var body: some View {
        let side = size * textScale
        ZStack {
            ForEach(Array(icon.parts.enumerated()), id: \.offset) { _, part in
                layer(part, side: side)
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func layer(_ part: QIconPart, side: CGFloat) -> some View {
        let shape = QIconPartShape(part: part)
        switch part.paint {
        case .fill:
            shape.fill(.foreground)
        case .evenOdd:
            shape.fill(.foreground, style: FillStyle(eoFill: true))
        case .stroke:
            // Stroked icon pieces are drawn as a 2-unit pen line in the 24-unit box. This is the
            // glyph itself, not a separator, so it does not break the no-lines rule.
            shape.stroke(
                .foreground,
                style: StrokeStyle(lineWidth: side / 12, lineCap: .round, lineJoin: .round)
            )
        }
    }
}

private struct QIconPartShape: Shape {
    let part: QIconPart

    func path(in rect: CGRect) -> Path {
        part.path(in: rect)
    }
}
