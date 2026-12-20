import SwiftUI
import QuibleeCore

/// The map's dark dotted canvas. Drag pans, pinch zooms, a double tap fits everything.
///
/// Node taps that end a pan are ignored, so moving the map never opens a node by accident.
@MainActor
struct MindMapCanvas: View {
    let layout: MindMapLayout
    @Binding var camera: MindMapCamera?
    let landingId: UUID?
    let areaTitle: (Reel) -> String?
    let fitInsets: EdgeInsets
    let onTap: (MindMapLayout.Node) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var panStart: MindMapCamera?
    @State private var pinchStart: MindMapCamera?
    @State private var lastMove = Date.distantPast

    private static let tapQuietTime: TimeInterval = 0.3

    var body: some View {
        GeometryReader { proxy in
            let viewport = proxy.size
            let current = camera ?? MindMapCamera.initial(content: layout.size, viewport: viewport)
            ZStack(alignment: .topLeading) {
                MindMapDots()
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { fit(viewport: viewport) }
                    .accessibilityHidden(true)
                world
                    .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
                    .scaleEffect(current.zoom, anchor: .topLeading)
                    .offset(current.offset)
            }
            .frame(width: viewport.width, height: viewport.height, alignment: .topLeading)
            .clipped()
            .contentShape(Rectangle())
            .simultaneousGesture(panGesture(current: current))
            .simultaneousGesture(pinchGesture(current: current, viewport: viewport))
            .onAppear {
                if camera == nil { camera = current }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Your map")
            .accessibilityAction(named: "Fit everything") { fit(viewport: viewport) }
        }
    }

    private var world: some View {
        ZStack(alignment: .topLeading) {
            ForEach(layout.wires) { wire in
                MindMapWireView(wire: wire)
            }
            ForEach(layout.nodes) { node in
                MindMapNodeView(
                    node: node,
                    areaTitle: reel(of: node).flatMap(areaTitle),
                    isLanding: isLanding(node),
                    action: { tap(node) }
                )
            }
        }
    }

    // MARK: Gestures

    private func panGesture(current: MindMapCamera) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                let start = panStart ?? current
                if panStart == nil { panStart = start }
                lastMove = Date()
                camera = MindMapCamera(
                    offset: CGSize(
                        width: start.offset.width + value.translation.width,
                        height: start.offset.height + value.translation.height
                    ),
                    zoom: start.zoom
                )
            }
            .onEnded { _ in
                panStart = nil
                lastMove = Date()
            }
    }

    private func pinchGesture(current: MindMapCamera, viewport: CGSize) -> some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let start = pinchStart ?? current
                if pinchStart == nil {
                    pinchStart = start
                    panStart = nil
                }
                lastMove = Date()
                let centre = CGPoint(x: viewport.width / 2, y: viewport.height / 2)
                camera = start.zoomed(to: start.zoom * value.magnification, around: centre)
            }
            .onEnded { _ in
                pinchStart = nil
                lastMove = Date()
                QHaptics.shared.play(.select)
            }
    }

    private func fit(viewport: CGSize) {
        QHaptics.shared.play(.navigate)
        let fitted = MindMapCamera.fit(content: layout.size, viewport: viewport, insets: fitInsets)
        qWithAnimation(QMotion.heavy, reduceMotion: reduceMotion) { camera = fitted }
    }

    private func tap(_ node: MindMapLayout.Node) {
        guard Date().timeIntervalSince(lastMove) > Self.tapQuietTime else { return }
        onTap(node)
    }

    // MARK: Lookups

    private func reel(of node: MindMapLayout.Node) -> Reel? {
        if case .reel(let reel, _, _, _) = node.kind { return reel }
        return nil
    }

    private func isLanding(_ node: MindMapLayout.Node) -> Bool {
        guard let landingId, let reel = reel(of: node) else { return false }
        return reel.id == landingId
    }
}

/// The dot grid behind the map. It stays still while the map moves, like a sheet of paper.
private struct MindMapDots: View {
    private static let spacing: CGFloat = 22
    private static let dot: CGFloat = 2.4

    var body: some View {
        GeometryReader { proxy in
            let columns = Int(proxy.size.width / Self.spacing) + 1
            let rows = Int(proxy.size.height / Self.spacing) + 1
            VStack(spacing: 0) {
                ForEach(0..<rows, id: \.self) { _ in
                    HStack(spacing: 0) {
                        ForEach(0..<columns, id: \.self) { _ in
                            Circle()
                                .fill(QColor.brightLight.opacity(0.09))
                                .frame(width: Self.dot, height: Self.dot)
                                .frame(width: Self.spacing, height: Self.spacing)
                        }
                    }
                }
            }
            .drawingGroup()
        }
        .background(QColor.groundDeep)
        .ignoresSafeArea()
    }
}
