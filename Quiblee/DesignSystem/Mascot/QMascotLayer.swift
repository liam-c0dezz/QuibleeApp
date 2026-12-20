import SwiftUI

/// Keeps Quib in front. He must never be covered by a card, a sheet or a speech bubble.
///
/// How to place him:
/// - Inside a `ZStack`, `HStack` or `VStack` next to other views: `QMascot` already carries
///   `.zIndex(QMascotLayer.top)`, so he draws above his siblings even while a move scales him
///   past his frame.
/// - Over a whole screen or card: put him in `.qMascotOverlay { QMascot(...) }` on the
///   outermost view of that screen. An overlay always draws after the view it decorates.
/// - In a sheet, popover or full-screen cover: these are separate windows above the screen, so
///   a mascot on the screen underneath is always covered. Put him inside the sheet's own
///   content, with `.qMascotOverlay` on the sheet's root view.
public enum QMascotLayer {
    /// The z-index for Quib. Higher than anything else the app sets (cards use 0 or 1).
    public static let top: Double = 1_000
}

public extension View {
    /// Raises this view above its siblings in the same stack, the way `QMascot` sits.
    /// Use it on a container that holds Quib, such as `QMascotTalk`, when that container
    /// shares a stack with cards.
    func qMascotOnTop() -> some View {
        zIndex(QMascotLayer.top)
    }

    /// Draws `mascot` above this whole view, aligned by `alignment`, so nothing in this view
    /// can cover him. He lets touches through to the view below unless `allowsTaps` is true
    /// (pass true when the mascot is a button).
    func qMascotOverlay<Mascot: View>(
        alignment: Alignment = .bottomTrailing,
        allowsTaps: Bool = false,
        @ViewBuilder _ mascot: () -> Mascot
    ) -> some View {
        overlay(alignment: alignment) {
            mascot()
                .allowsHitTesting(allowsTaps)
                .zIndex(QMascotLayer.top)
        }
    }
}
