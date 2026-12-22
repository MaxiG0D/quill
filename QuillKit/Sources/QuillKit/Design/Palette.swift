import SwiftUI

/// The color tokens from the design's Tokens page.
///
/// Roles: accent marks unread mail, pins and counts. Warm is for Compose and stars.
/// Destructive is for Delete.
enum Palette {
    static let background = Color(light: 0xF5F6F3, dark: 0x0F1514)
    static let surface = Color(light: 0xFFFFFF, dark: 0x1A2220)
    static let fill = Color(light: 0xECEEE9, dark: 0x232C2A)
    static let separator = Color(light: 0xE1E4DE, dark: 0x29332F)
    static let label = Color(light: 0x151918, dark: 0xEDF1EF)
    static let secondaryLabel = Color(light: 0x5D6561, dark: 0x94A09B)
    /// The preview line of mail that has been read.
    static let tertiaryLabel = Color(light: 0x676F6B, dark: 0x86928D)
    static let accent = Color(light: 0x0B6E69, dark: 0x4CC2B5)
    /// Web addresses in message text.
    static let link = Color(light: 0x0A5FD6, dark: 0x6AA9FF)
    static let accentFill = Color(light: 0x0B6E69, dark: 0x0F7A71)
    static let accentTint = Color(light: 0xDCECE8, dark: 0x14302C)
    static let warm = Color(light: 0xB8501F, dark: 0xF2A274)
    static let warmFill = Color(light: 0xC4562A, dark: 0xC4562A)
    static let destructive = Color(light: 0xC62828, dark: 0xFF7A72)
    static let destructiveFill = Color(light: 0xC62828, dark: 0xC93434)
    static let neutralFill = Color(light: 0x5D6561, dark: 0x3C4744)

    /// The envelope a sent message leaves in.
    static let envelope = Color(light: 0xE6F1ED, dark: 0xDDE7E3)
    static let envelopeFlap = Color(light: 0xD6E7E2, dark: 0xC9D9D4)
    static let envelopeInside = Color(light: 0xB9D2CB, dark: 0x9DB8B0)

    /// Text and glyphs that sit on a filled accent, warm or destructive surface.
    static let onFill = Color.white
    /// Quieter text on a filled accent surface.
    static let onAccentSecondary = Color(hex: 0xD3E8E4)
    /// Unread marks, pins and stars on a filled accent surface.
    static let onAccentWarm = Color(hex: 0xFFC3A0)
    /// Swipe pills under a row that is itself filled with the accent.
    static let accentDeep = Color(light: 0x064A47, dark: 0x0A524C)
    /// The top of the Inbox header gradient, which fades into `background`.
    static let heroTop = Color(light: 0xC5E2DB, dark: 0x17463F)
}
