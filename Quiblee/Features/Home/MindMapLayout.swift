import SwiftUI
import QuibleeCore

/// Where every node and connector of the map sits, in map points before zoom.
///
/// In plain logic:
/// - The "Reels you send" start node sits on the left, centred vertically.
/// - Each reel is a row: its node in the second column, then its plan's steps in order to the
///   right, or one dashed "Turn this into a plan" node when it has no plan yet.
/// - With no reels, one dashed "Send a reel" node waits where the first reel will land.
/// - Connectors run from the right edge of one node to the left edge of the next.
@MainActor
struct MindMapLayout {
    enum Kind: Equatable {
        case start(count: Int)
        case empty
        case reel(Reel, planned: Bool, done: Int, total: Int)
        case step(PlanStep, index: Int, isLast: Bool, isDone: Bool)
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

    static let nodeWidth: CGFloat = 210
    static let nodeHeight: CGFloat = 86
    static let startWidth: CGFloat = 170
    static let columnGap: CGFloat = 250
    static let rowGap: CGFloat = 132
    static let startX: CGFloat = 40
    static let reelX: CGFloat = startX + startWidth + 80
    static let topInset: CGFloat = 60
    static let edgeInset: CGFloat = 60

    private(set) var nodes: [Node] = []
    private(set) var wires: [Wire] = []
    private(set) var size: CGSize = .zero

    init(reels: [Reel], app: AppState) {
        let rows = max(reels.count, 1)
        let height = CGFloat(rows) * Self.rowGap + 120
        let centreY = height / 2
        let startFrame = CGRect(
            x: Self.startX, y: centreY - Self.nodeHeight / 2, width: Self.startWidth, height: Self.nodeHeight
        )
        nodes.append(Node(id: "start", kind: .start(count: reels.count), frame: startFrame, order: 0))
        var columns = 1
        if reels.isEmpty {
            let frame = Self.frame(column: 0, centreY: centreY)
            nodes.append(Node(id: "empty", kind: .empty, frame: frame, order: 1))
            wires.append(Wire(id: "w-empty", from: Self.rightEdge(startFrame), to: Self.leftEdge(frame), isHot: false, order: 1))
        }
        for (row, reel) in reels.enumerated() {
            let used = addRow(reel: reel, row: row, start: startFrame, app: app)
            columns = max(columns, used)
        }
        let width = Self.reelX + Self.columnGap * CGFloat(columns - 1) + Self.nodeWidth + Self.edgeInset
        size = CGSize(width: width, height: height)
    }

    /// Adds one reel's row and returns how many columns it used.
    private mutating func addRow(reel: Reel, row: Int, start: CGRect, app: AppState) -> Int {
        let centreY = Self.topInset + CGFloat(row) * Self.rowGap + Self.nodeHeight / 2
        let plan = app.plan(forReel: reel.id)
        let steps = plan?.steps.sorted { $0.sort < $1.sort } ?? []
        let done = steps.filter { FocusProgress.isDone($0, in: app) }.count
        let reelFrame = Self.frame(column: 0, centreY: centreY)
        let rowOrder = row * 2 + 1
        nodes.append(Node(
            id: "reel-\(reel.id.uuidString)",
            kind: .reel(reel, planned: plan != nil, done: done, total: steps.count),
            frame: reelFrame, order: rowOrder
        ))
        wires.append(Wire(
            id: "w-reel-\(reel.id.uuidString)", from: Self.rightEdge(start), to: Self.leftEdge(reelFrame),
            isHot: plan != nil, order: rowOrder
        ))
        guard plan != nil, !steps.isEmpty else {
            let lockedFrame = Self.frame(column: 1, centreY: centreY)
            nodes.append(Node(
                id: "lock-\(reel.id.uuidString)", kind: .locked(reel, isLocked: !app.canGeneratePlan),
                frame: lockedFrame, order: rowOrder + 1
            ))
            wires.append(Wire(
                id: "w-lock-\(reel.id.uuidString)", from: Self.rightEdge(reelFrame), to: Self.leftEdge(lockedFrame),
                isHot: false, order: rowOrder + 1
            ))
            return 2
        }
        var previous = reelFrame
        for (index, step) in steps.enumerated() {
            let frame = Self.frame(column: index + 1, centreY: centreY)
            let isDone = FocusProgress.isDone(step, in: app)
            nodes.append(Node(
                id: "step-\(step.id.uuidString)",
                kind: .step(step, index: index, isLast: index == steps.count - 1, isDone: isDone),
                frame: frame, order: rowOrder + 1 + index
            ))
            wires.append(Wire(
                id: "w-step-\(step.id.uuidString)", from: Self.rightEdge(previous), to: Self.leftEdge(frame),
                isHot: isDone, order: rowOrder + 1 + index
            ))
            previous = frame
        }
        return steps.count + 1
    }

    private static func frame(column: Int, centreY: CGFloat) -> CGRect {
        CGRect(
            x: reelX + columnGap * CGFloat(column), y: centreY - nodeHeight / 2,
            width: nodeWidth, height: nodeHeight
        )
    }

    private static func rightEdge(_ rect: CGRect) -> CGPoint { CGPoint(x: rect.maxX, y: rect.midY) }
    private static func leftEdge(_ rect: CGRect) -> CGPoint { CGPoint(x: rect.minX, y: rect.midY) }
}

/// Pan and zoom of the map. `offset` is where the map's top-left corner sits on screen.
struct MindMapCamera: Equatable {
    var offset: CGSize
    var zoom: CGFloat

    static let minZoom: CGFloat = 0.4
    static let maxZoom: CGFloat = 1.4
    static let step: CGFloat = 0.15
    static let initialZoom: CGFloat = 0.74

    static func clamp(_ zoom: CGFloat) -> CGFloat { min(max(zoom, minZoom), maxZoom) }

    /// The preview's first view: near the left edge, centred vertically, a little zoomed out.
    static func initial(content: CGSize, viewport: CGSize) -> MindMapCamera {
        let zoom = initialZoom
        return MindMapCamera(
            offset: CGSize(width: 12, height: ((viewport.height - content.height * zoom) / 2).rounded()),
            zoom: zoom
        )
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
