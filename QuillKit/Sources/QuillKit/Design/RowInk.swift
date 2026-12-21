import SwiftUI

/// The colors a mail row draws with. They flip when the row sits on a solid accent surface:
/// the pinned card, and the selected row in the wide layout.
struct RowInk {
    let label: Color
    let secondary: Color
    let tertiary: Color
    /// Unread times, clocks and chip text.
    let accent: Color
    /// The unread mark and the pin.
    let mark: Color
    let warm: Color

    static let onSurface = RowInk(
        label: Palette.label,
        secondary: Palette.secondaryLabel,
        tertiary: Palette.tertiaryLabel,
        accent: Palette.accent,
        mark: Palette.accent,
        warm: Palette.warm
    )

    static let onAccent = RowInk(
        label: Palette.onFill,
        secondary: Palette.onAccentSecondary,
        tertiary: Palette.onAccentSecondary,
        accent: Palette.onFill,
        mark: Palette.onAccentWarm,
        warm: Palette.onAccentWarm
    )
}

extension EnvironmentValues {
    /// True inside a row drawn on `Palette.accentFill`.
    @Entry var isOnAccent = false

    var rowInk: RowInk { isOnAccent ? .onAccent : .onSurface }
}
