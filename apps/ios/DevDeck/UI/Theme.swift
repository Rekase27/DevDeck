import SwiftUI

/// Calm, monochrome-first iPadOS dark palette inspired by Apple Pro apps, Linear, and ATLAS.
/// Avoids competing neon accents so code, notes, and web content stay the primary focus.
enum DevDeckPalette {
    // Surfaces
    static let bg = Color(red: 0.059, green: 0.067, blue: 0.082)              // #0F1115
    static let surface = Color(red: 0.086, green: 0.098, blue: 0.122)         // #16191F
    static let surfaceElevated = Color(red: 0.118, green: 0.133, blue: 0.169) // #1E222B
    static let surfaceHover = Color(red: 0.149, green: 0.169, blue: 0.212)    // #262B36
    static let border = Color.white.opacity(0.08)
    static let borderStrong = Color.white.opacity(0.14)

    // Typography
    static let textPrimary = Color(red: 0.953, green: 0.957, blue: 0.965)     // #F3F4F6
    static let textSecondary = Color(red: 0.612, green: 0.639, blue: 0.686)   // #9CA3AF
    static let textMuted = Color(red: 0.451, green: 0.482, blue: 0.541)       // #737B8A

    // Single primary accent + restrained semantic statuses
    static let accent = Color(red: 0.231, green: 0.510, blue: 0.965)          // #3B82F6
    static let accentSoft = Color(red: 0.231, green: 0.510, blue: 0.965).opacity(0.16)
    static let success = Color(red: 0.133, green: 0.773, blue: 0.369)         // #22C55E
    static let warning = Color(red: 0.961, green: 0.620, blue: 0.043)         // #F59E0B
    static let danger = Color(red: 0.937, green: 0.267, blue: 0.267)          // #EF4444

    // Compatibility aliases so existing callers remain clean
    static let sky = accent
    static let emerald = success
    static let amber = warning
    static let rose = danger
    static let teal = accent
    static let violet = accent
}
