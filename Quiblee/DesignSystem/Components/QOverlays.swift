import SwiftUI

// Toast and bottom sheet. Both are frosted white cards with ink text on a soft shadow.

/// A card that drops in from the top with a small tinted icon tile at its leading edge.
public struct QToast: View {
    private let message: String
    private let icon: QIcon?
    private let tint: Color

    public init(_ message: String, icon: QIcon? = nil, tint: Color = QColor.bright) {
        self.message = message
        self.icon = icon
        self.tint = tint
    }

    public var body: some View {
        HStack(spacing: QSpace.m) {
            ZStack {
                RoundedRectangle(cornerRadius: QRadius.slab, style: .continuous)
                    .fill(tint)
                if let icon {
                    QIconView(icon, size: 19)
                        .foregroundStyle(QColor.ink)
                }
            }
            .frame(width: 36, height: 36)
            .accessibilityHidden(true)
            Text(message)
                .qText(.bodyStrong)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(QSpace.m)
        .qSlabBackground(.raised, radius: QRadius.slab, offset: QOffset.rest, grain: false)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
    }
}

private struct QToastModifier: ViewModifier {
    @Binding var isPresented: Bool
    let message: String
    let icon: QIcon?
    let tint: Color
    let duration: Double
    let haptic: QHaptic
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if isPresented {
                QToast(message, icon: icon, tint: tint)
                    .padding(.horizontal, QSpace.margin)
                    .padding(.top, QSpace.s)
                    .transition(transition)
                    .qMagnetic(limit: 30, axis: .vertical, haptic: nil)
                    .onTapGesture { dismiss() }
                    .task(id: message) { @MainActor in
                        QHaptics.shared.play(haptic)
                        try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
                        guard !Task.isCancelled else { return }
                        dismiss()
                    }
            }
        }
        .animation(QMotion.reduced(QMotion.heavy, reduceMotion: reduceMotion), value: isPresented)
    }

    private var transition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity)
    }

    private func dismiss() {
        isPresented = false
    }
}

public extension View {
    /// Shows a `QToast` at the top while `isPresented` is true; it dismisses itself after `duration`.
    func qToast(
        isPresented: Binding<Bool>,
        message: String,
        icon: QIcon? = nil,
        tint: Color = QColor.bright,
        duration: Double = 2.6,
        haptic: QHaptic = .soft
    ) -> some View {
        modifier(QToastModifier(
            isPresented: isPresented,
            message: message,
            icon: icon,
            tint: tint,
            duration: duration,
            haptic: haptic
        ))
    }
}

/// Bottom sheet: a white card rising from the bottom edge over an ink scrim. Drag down to dismiss.
public struct QBottomSheet<SheetContent: View>: View {
    @Binding private var isPresented: Bool
    private let content: SheetContent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGFloat = 0

    private let dismissThreshold: CGFloat = 120
    private static var scrimOpacity: Double { 0.35 }

    public init(isPresented: Binding<Bool>, @ViewBuilder content: () -> SheetContent) {
        self._isPresented = isPresented
        self.content = content()
    }

    public var body: some View {
        ZStack(alignment: .bottom) {
            if isPresented {
                QColor.ink.opacity(Self.scrimOpacity)
                    .ignoresSafeArea()
                    .onTapGesture { close() }
                    .accessibilityLabel("Close")
                    .accessibilityAddTraits(.isButton)
                    .transition(.opacity)
                sheet
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom))
            }
        }
        .animation(QMotion.reduced(QMotion.heavy, reduceMotion: reduceMotion), value: isPresented)
        .onChange(of: isPresented) { _, presented in
            if presented { QHaptics.shared.play(.soft) }
            dragOffset = 0
        }
    }

    private var sheet: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: QRadius.card,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: QRadius.card,
            style: .continuous
        )
        return content
            .padding(.top, QSpace.xl)
            .padding(.horizontal, QSpace.margin)
            .padding(.bottom, QSpace.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                shape
                    .fill(QGradient.white)
                    .shadow(color: QColor.ink.opacity(0.2), radius: 18, x: 0, y: -6)
                    .ignoresSafeArea(edges: .bottom)
            }
            .offset(y: dragOffset)
            .gesture(sheetDrag)
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape) { close() }
    }

    private var sheetDrag: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                let y = value.translation.height
                dragOffset = y > 0 ? y : qRubberBanded(y, limit: 40)
            }
            .onEnded { value in
                if value.translation.height > dismissThreshold {
                    close()
                } else {
                    withAnimation(QMotion.reduced(QMotion.bouncy, reduceMotion: reduceMotion)) { dragOffset = 0 }
                }
            }
    }

    private func close() {
        isPresented = false
    }
}

public extension View {
    /// Presents a `QBottomSheet` over this view.
    func qBottomSheet<SheetContent: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping () -> SheetContent
    ) -> some View {
        overlay {
            QBottomSheet(isPresented: isPresented, content: content)
        }
    }
}
