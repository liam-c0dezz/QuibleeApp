import SwiftUI

/// Spacing scale, roughly 1.55x per step. See DESIGN.md section 2.3.
public enum QSpace {
    public static let xxs: CGFloat = 2
    public static let xs: CGFloat = 4
    public static let s: CGFloat = 8
    public static let m: CGFloat = 14
    public static let l: CGFloat = 22
    public static let xl: CGFloat = 34
    public static let xxl: CGFloat = 52
    public static let xxxl: CGFloat = 84

    /// Screen side margin.
    public static let margin: CGFloat = l

    /// Even padding inside cards.
    public static let plinth = EdgeInsets(top: 18, leading: 18, bottom: 18, trailing: 18)

    /// Compact padding for small cards and chips.
    public static let plinthCompact = EdgeInsets(top: m, leading: m, bottom: m, trailing: m)
}

/// Corner radius roles. See DESIGN.md section 2.4.
public enum QRadius {
    public static let none: CGFloat = 0
    public static let slab: CGFloat = 20
    public static let card: CGFloat = 22
    public static let pill: CGFloat = 999
}

/// Elevation offsets. Cards sit flat on a soft shadow, so the resting offset is zero; the
/// pressed and lifted values are small nudges for touch feedback.
public enum QOffset {
    public static let rest = CGSize.zero
    public static let pressed = CGSize(width: 0, height: 2)
    public static let lifted = CGSize(width: 0, height: -4)
    public static let flat = CGSize.zero
}
