import SwiftUI
import QuibleeCore

/// Where every cloud, drop and rain line of the sky map sits, in map points before zoom.
///
/// In plain logic:
/// - Each saved reel is a column with its cloud at the top.
/// - A reel with a plan has its steps hanging below the cloud as a chain of drops, in order.
/// - A reel with no plan yet is a holding cloud with one "Make it rain" node under it.
/// - With no reels, one cloud waits where the first reel will gather.
/// - Rain lines run from the bottom edge of one node to the top edge of the next.
@MainActor
struct MindMapLayout {
    enum Kind: Equatable {
        case empty
        case reel(Reel, planned: Bool, done: Int, total: Int)
        case step(PlanStep, index: Int, isLast: Bool, isDone: Bool, isNext: Bool)
        case locked(Reel, isLocked: Bool)
    }

    struct Node: Identifiable {
        let id: String
        let kind: Kind
        let frame: CGRect
        /// Order of entrance, for the staggered arrival.
        let order: Int
    }

    struct Wire: Identifiable {
        let id: String
        let from: CGPoint
        let to: CGPoint
        let isHot: Bool
        let order: Int
    }

    static let cloudWidth: CGFloat = 230
    /// The cloud picture is 980 by 620.
    static let cloudHeight: CGFloat = cloudWidth * 620 / 980
    static let dropWidth: CGFloat = 206
    static let dropHeight: CGFloat = 70
    static let rainHeight: CGFloat = 56
    static let lineGap: CGFloat = 26
    static let columnGap: CGFloat = 262
    static let edgeInset: CGFloat = 36
    static let topInset: CGFloat = 24

    private(set) var nodes: [Node] = []
    private(set) var wires: [Wire] = []
    private(set) var size: CGSize = .zero

    init(reels: [Reel], app: AppState) {
        var lowest = Self.topInset + Self.cloudHeight
        if reels.isEmpty {
            nodes.append(Node(id: "empty", kind: .empty, frame: Self.cloudFrame(column: 0), order: 0))
        }
        for (column, reel) in reels.enumerated() {
            lowest = max(lowest, addColumn(reel: reel, column: column, app: app))
        }
        let columns = CGFloat(max(reels.count, 1))
        let width = Self.edgeInset * 2 + Self.cloudWidth + Self.columnGap * (columns - 1)
        size = CGSize(width: width, height: lowest + Self.edgeInset)
    }

    /// Adds one reel's column and returns the bottom edge of its lowest node.
    private mutating func addColumn(reel: Reel, column: Int, app: AppState) -> CGFloat {
        let plan = app.plan(forReel: reel.id)
        let steps = plan?.steps.sorted { $0.sort < $1.sort } ?? []
        let done = steps.filter { FocusProgress.isDone($0, in: app) }.count
        let cloud = Self.cloudFrame(column: column)
        let order = column * 2
        nodes.append(Node(
            id: "reel-\(reel.id.uuidString)",
            kind: .reel(reel, planned: plan != nil, done: done, total: steps.count),
            frame: cloud, order: order
        ))
        guard let plan, !steps.isEmpty else {
            let frame = Self.below(cloud, height: Self.rainHeight)
            nodes.append(Node(
                id: "lock-\(reel.id.uuidString)", kind: .locked(reel, isLocked: !app.canGeneratePlan),
                frame: frame, order: order + 1
            ))
            wires.append(Self.wire(id: "w-lock-\(reel.id.uuidString)", cloud, frame, isHot: false, order: order + 1))
            return frame.maxY
        }
        let nextId = FocusProgress.nextStep(plan, in: app)?.id
        var previous = cloud
        for (index, step) in steps.enumerated() {
            let frame = Self.below(previous, height: Self.dropHeight)
            let isDone = FocusProgress.isDone(step, in: app)
            nodes.append(Node(
                id: "step-\(step.id.uuidString)",
                kind: .step(
                    step, index: index, isLast: index == steps.count - 1, isDone: isDone, isNext: step.id == nextId
                ),
                frame: frame, order: order + 1 + index
            ))
            wires.append(Self.wire(
                id: "w-step-\(step.id.uuidString)", previous, frame, isHot: isDone, order: order + 1 + index
            ))
            previous = frame
        }
        return previous.maxY
    }

    private static func cloudFrame(column: Int) -> CGRect {
        CGRect(
            x: edgeInset + columnGap * CGFloat(column), y: topInset, width: cloudWidth, height: cloudHeight
        )
    }

    /// A drop-wide frame hanging under `upper`, centred on it, one rain line below.
    private static func below(_ upper: CGRect, height: CGFloat) -> CGRect {
        CGRect(x: upper.midX - dropWidth / 2, y: upper.maxY + lineGap, width: dropWidth, height: height)
    }

    private static func wire(id: String, _ upper: CGRect, _ lower: CGRect, isHot: Bool, order: Int) -> Wire {
        Wire(
            id: id, from: CGPoint(x: upper.midX, y: upper.maxY), to: CGPoint(x: lower.midX, y: lower.minY),
            isHot: isHot, order: order
        )
    }
}

/// Pan and zoom of the sky map. `offset` is where the map's top-left corner sits on screen.
struct MindMapCamera: Equatable {
    var offset: CGSize
    var zoom: CGFloat

    static let minZoom: CGFloat = 0.4
    static let maxZoom: CGFloat = 1.4
    static let step: CGFloat = 0.15
    static let initialZoom: CGFloat = 0.74
    /// Room for the header above the first cloud, measured from the top of the screen.
    static let initialTop: CGFloat = 212

    static func clamp(_ zoom: CGFloat) -> CGFloat { min(max(zoom, minZoom), maxZoom) }

    /// The first view: just under the header, a little zoomed out, centred when the whole
    /// sky fits across the screen and starting at its first cloud when it does not.
    static func initial(content: CGSize, viewport: CGSize, top: CGFloat = MindMapCamera.initialTop) -> MindMapCamera {
        let zoom = initialZoom
        let spare = (viewport.width - content.width * zoom) / 2
        return MindMapCamera(offset: CGSize(width: max(12, spare.rounded()), height: top), zoom: zoom)
    }

    /// Everything on screen, centred, never larger than life.
    static func fit(content: CGSize, viewport: CGSize, insets: EdgeInsets) -> MindMapCamera {
        let usable = CGSize(
            width: max(viewport.width - insets.leading - insets.trailing, 1),
            height: max(viewport.height - insets.top - insets.bottom, 1)
        )
        let zoom = clamp(min(1, usable.width / max(content.width, 1), usable.height / max(content.height, 1)))
        // When the map is still wider or taller than the screen, its start stays in view.
        let x = insets.leading + max(0, (usable.width - content.width * zoom) / 2)
        let y = insets.top + max(0, (usable.height - content.height * zoom) / 2)
        return MindMapCamera(offset: CGSize(width: x, height: y), zoom: zoom)
    }

    /// Zooms around a point on screen, keeping that point still.
    func zoomed(to newZoom: CGFloat, around anchor: CGPoint) -> MindMapCamera {
        let target = Self.clamp(newZoom)
        let ratio = target / zoom
        return MindMapCamera(
            offset: CGSize(
                width: anchor.x - (anchor.x - offset.width) * ratio,
                height: anchor.y - (anchor.y - offset.height) * ratio
            ),
            zoom: target
        )
    }
}
