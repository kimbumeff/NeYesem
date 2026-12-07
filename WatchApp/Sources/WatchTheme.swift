import SwiftUI

/// The phone app's warm palette, dark variants only (watchOS is always dark).
/// Mirrors App/Sources/Design/Theme.swift; kept local because the watch does not link the app.
enum WatchPalette {
    /// Main accent (ripe tomato).
    static let tomato = Color(watchHex: 0xFF7656)
    static let tomatoDeep = Color(watchHex: 0xE2502F)
    /// "Bought" / success (olive).
    static let olive = Color(watchHex: 0x82C873)
    /// Time and freshness (saffron).
    static let saffron = Color(watchHex: 0xF6C04F)
    /// Special moments (plum).
    static let plum = Color(watchHex: 0xD394C4)
    /// Primary text.
    static let ink = Color(watchHex: 0xF8EFE5)
    /// Secondary text.
    static let inkSoft = Color(watchHex: 0xBBA999)
    /// Row surfaces.
    static let card = Color(watchHex: 0x251C17)
    /// Dark roast: text placed on tomato / saffron.
    static let paper = Color(watchHex: 0x17110E)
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
