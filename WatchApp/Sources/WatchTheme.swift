import SwiftUI

/// The phone app's palette, dark variants only (watchOS is always dark, on #000000).
/// Mirrors the dark column of docs/design/SYSTEM.md §v3 (v3.1 charcoal); kept local because the
/// watch does not link the app.
/// v1 names are kept until the watch screens are migrated.
enum WatchPalette {
    /// Coral accent (`accent`).
    static let tomato = Color(watchHex: 0xFF5A45)
    /// Pressed coral (`accentPressed`).
    static let tomatoDeep = Color(watchHex: 0xFF8A78)
    /// "Bought" / success (`olive`).
    static let olive = Color(watchHex: 0x45B96F)
    /// Time and freshness (`mustard`).
    static let saffron = Color(watchHex: 0xE8A93A)
    /// Chef / special moments (`cobalt`).
    static let plum = Color(watchHex: 0xFF8A78)
    /// Primary text (`ink`).
    static let ink = Color(watchHex: 0xF2F2EF)
    /// Secondary text (`inkSoft`).
    static let inkSoft = Color(watchHex: 0x9A9A94)
    /// Row surfaces (`raised`).
    static let card = Color(watchHex: 0x1D1D1C)
    /// Charcoal (`paper` / `onAccent`): text placed on the accent.
    static let paper = Color(watchHex: 0x111111)
}

extension Color {
    init(watchHex hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

enum WatchFormat {
    /// "4:05", "1:02:30", or "Süre doldu".
    static func countdown(_ seconds: Int) -> String {
        guard seconds > 0 else { return "Süre doldu" }
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let secs = seconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }

    /// Spoken form for VoiceOver: "4 dakika 5 saniye".
    static func spokenCountdown(_ seconds: Int) -> String {
        guard seconds > 0 else { return "Süre doldu" }
        let minutes = seconds / 60
        let secs = seconds % 60
        if minutes == 0 { return "\(secs) saniye" }
        if secs == 0 { return "\(minutes) dakika" }
        return "\(minutes) dakika \(secs) saniye"
    }
}
