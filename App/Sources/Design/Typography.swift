import NeYesemCore
import os
import SwiftUI
import UIKit

// Type roles (docs/design/SYSTEM.md §v3). New York (system serif) for headlines and reading text,
// SF Pro for UI and numerals (tabular). Use `.typeStyle(.role)` in screen code. Archivo stays
// bundled for old call sites (`Font.display`) but no role uses it.

/// Bundled Archivo Condensed faces (App/Resources/Fonts, registered through `UIAppFonts`).
enum ArchivoFont {
    static let extraBold = "ArchivoCondensed-ExtraBold"
    static let semiBold = "ArchivoCondensed-SemiBold"

    /// Both faces are registered. When not, Archivo roles fall back to condensed SF Pro.
    static let isAvailable: Bool =
        UIFont(name: extraBold, size: 12) != nil && UIFont(name: semiBold, size: 12) != nil

    /// Logs (DEBUG only) when the bundled fonts did not register. It deliberately does not
    /// assert: a crash would fail every UI test, while the condensed fallback stays readable and
    /// the CI screenshots show the difference.
    static func verifyRegistration() {
        #if DEBUG
        if !isAvailable {
            Logger(subsystem: "com.neyesem.app", category: "Fonts")
                .error("Archivo Condensed is not registered; check UIAppFonts and App/Resources/Fonts.")
        }
        #endif
    }

    /// Archivo at `size`, scaled with Dynamic Type relative to `style` (no cap), or the condensed
    /// system fallback.
    static func font(_ name: String, size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        guard isAvailable else {
            return Font.system(style, weight: name == semiBold ? .semibold : .heavy).width(.condensed)
        }
        return Font.custom(name, size: size, relativeTo: style)
    }
}

/// The app's language for case mapping and formatting ("tr" unless the app runs in English).
enum AppLocale {
    /// The app's chosen language (`LanguageSettings`), not necessarily the phone's.
    static var languageCode: String {
        ContentLocale.current.rawValue
    }

    static var isTurkish: Bool { languageCode.hasPrefix("tr") }

    static var locale: Locale { Locale(identifier: isTurkish ? "tr_TR" : languageCode) }

    /// Turkish-aware uppercasing (i → İ only in Turkish), for kickers.
    static func uppercased(_ text: String) -> String {
        text.uppercased(with: locale)
    }
}

enum TypeRole: CaseIterable {
    case display, title1, title2
    case numeralXL, numeralL, numeralM, numeralS
    case lede, reading, readingLarge
    case rowTitle, body, callout, button, meta, footnote, kicker, caption
}

extension TypeRole {
    /// Fixed-size roles: default size, cap at accessibility sizes, numeral flag (numerals are SF Pro
    /// tabular, the rest New York semibold). `nil` for roles that use a system text style directly.
    fileprivate var archivo: (name: String, size: CGFloat, cap: CGFloat, isNumeral: Bool)? {
        switch self {
        case .display: return (ArchivoFont.extraBold, 36, 56, false)
        case .title1: return (ArchivoFont.extraBold, 30, 46, false)
        case .title2: return (ArchivoFont.extraBold, 23, 38, false)
        case .numeralXL: return (ArchivoFont.extraBold, 56, 84, true)
        case .numeralL: return (ArchivoFont.extraBold, 34, 52, true)
        case .numeralM: return (ArchivoFont.semiBold, 20, 30, true)
        case .numeralS: return (ArchivoFont.semiBold, 15, 24, true)
        case .lede, .reading, .readingLarge, .rowTitle, .body, .callout, .button, .meta, .footnote, .kicker, .caption:
            return nil
        }
    }

    /// Dynamic Type text style the role scales with.
    var textStyle: Font.TextStyle {
        switch self {
        case .display, .numeralXL, .numeralL: return .largeTitle
        case .title1: return .title
        case .title2, .readingLarge: return .title2
        case .numeralM, .lede: return .title3
        case .numeralS, .meta: return .subheadline
        case .reading, .body: return .body
        case .rowTitle, .button: return .headline
        case .callout: return .callout
        case .footnote: return .footnote
        case .kicker, .caption: return .caption
        }
    }

    /// Point size at the Large content size.
    var baseSize: CGFloat {
        if let archivo { return archivo.size }
        switch self {
        case .lede: return 19
        case .reading, .rowTitle, .body, .button: return 17
        case .readingLarge: return 22
        case .callout: return 16
        case .meta: return 15
        case .footnote: return 13
        default: return 12
        }
    }

    var tracking: CGFloat {
        switch self {
        case .display: return -0.5
        case .title1: return -0.3
        case .title2: return -0.2
        case .numeralXL: return -1
        case .numeralL: return -0.4
        case .kicker: return 1.2
        default: return 0
        }
    }

    var lineSpacing: CGFloat {
        switch self {
        case .lede: return 5
        case .reading: return 6
        case .readingLarge: return 7
        default: return 0
        }
    }

    /// Font for system roles (SF Pro / New York), following Dynamic Type without a cap.
    fileprivate var systemFont: Font {
        switch self {
        case .lede, .reading, .readingLarge: return .system(textStyle, design: .serif, weight: .regular)
        case .rowTitle, .button: return .system(textStyle, design: .default, weight: .semibold)
        case .kicker: return .system(textStyle, design: .default, weight: .bold)
        default: return .system(textStyle, design: .default, weight: .regular)
        }
    }

    /// The role's font for an already scaled point size (fixed roles clamp it to their cap).
    func font(scaledSize: CGFloat) -> Font {
        guard let archivo else { return systemFont }
        let size = min(scaledSize, archivo.cap)
        if archivo.isNumeral {
            return Font.system(size: size, weight: .semibold, design: .default).monospacedDigit()
        }
        return Font.system(size: size, weight: .semibold, design: .serif)
    }
}

/// Applies font (with Dynamic Type cap), tracking and line spacing of a `TypeRole`.
private struct TypeStyleModifier: ViewModifier {
    let role: TypeRole
    @ScaledMetric private var scaledSize: CGFloat

    init(role: TypeRole) {
        self.role = role
        _scaledSize = ScaledMetric(wrappedValue: role.baseSize, relativeTo: role.textStyle)
    }

    func body(content: Content) -> some View {
        content
            .font(role.font(scaledSize: scaledSize))
            .tracking(role.tracking)
            .lineSpacing(role.lineSpacing)
    }
}

extension View {
    /// Sets one of the SYSTEM.md §2.3 type roles. Kicker text must be uppercased by the caller
    /// (`Kicker` does it Turkish-aware); never use `.textCase(.uppercase)`.
    func typeStyle(_ role: TypeRole) -> some View {
        modifier(TypeStyleModifier(role: role))
    }
}

/// Section kicker: uppercased with the app locale (Turkish i/İ), `kicker` role, `inkSoft` default.
/// Pass already-localized text (`String(appLocalized: "Elindekiyle")`).
struct Kicker: View {
    let text: String
    var color: Color = .inkSoft

    init(_ text: String, color: Color = .inkSoft) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(verbatim: AppLocale.uppercased(text))
            .typeStyle(.kicker)
            .foregroundStyle(color)
            // Already upper-cased with Turkish rules; Form headers must not re-case it ("ISTEĞE").
            .textCase(nil)
            // Letter-spaced capitals at AX4–AX5 no longer fit one word per line on a phone
            // ("BOZULACAKLA / R"); kickers stop growing at AX2, still well above the default.
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

// MARK: - v1 font helpers (kept so unmigrated screens compile; new bodies follow v2 roles)

extension Font {
    /// v1 display titles. v2: 22pt and up → Archivo Condensed ExtraBold (title roles), smaller
    /// sizes → SF Pro Semibold (`rowTitle`). Follows Dynamic Type via the closest text style.
    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        let style = textStyle(for: size)
        guard size >= 22 else { return .system(style, design: .default, weight: .semibold) }
        return .system(style, design: .serif, weight: .semibold)
    }

    /// v1 rounded labels. SF Rounded is not used in v2; this is plain SF Pro now.
    static func rounded(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .default, weight: weight)
    }

    private static func textStyle(for size: CGFloat) -> Font.TextStyle {
        switch size {
        case 32...: return .largeTitle
        case 26..<32: return .title
        case 21..<26: return .title2
        case 19..<21: return .title3
        case 16..<19: return .headline
        case 14..<16: return .subheadline
        default: return .footnote
        }
    }

    /// v1 eyebrow label → the `kicker` role's font (SF Pro Semibold, caption).
    static let eyebrow = Font.system(.caption, design: .default, weight: .semibold)
}
