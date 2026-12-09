import SwiftUI

/// The phone app's palette, dark variants only (watchOS is always dark, on #000000).
/// Mirrors docs/design/SYSTEM.md §1.1 (v2); kept local because the watch does not link the app.
/// v1 names are kept until the watch screens are migrated.
enum WatchPalette {
    /// Coral accent (`accent`).
    static let tomato = Color(watchHex: 0xF08A6C)
    /// Pressed coral (`accentPressed`).
    static let tomatoDeep = Color(watchHex: 0xF6A58C)
    /// "Bought" / success (`olive`).
    static let olive = Color(watchHex: 0x8DB56A)
    /// Time and freshness (`mustard`).
    static let saffron = Color(watchHex: 0xE0A54A)
    /// Chef / special moments (`cobalt`).
    static let plum = Color(watchHex: 0xF6A58C)
    /// Primary text (`ink`).
    static let ink = Color(watchHex: 0xF3ECE2)
    /// Secondary text (`inkSoft`).
    static let inkSoft = Color(watchHex: 0xA89B8B)
    /// Row surfaces (`raised`).
    static let card = Color(watchHex: 0x241E19)
    /// Charcoal (`paper` / `onAccent`): text placed on the accent.
    static let paper = Color(watchHex: 0x16120F)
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
