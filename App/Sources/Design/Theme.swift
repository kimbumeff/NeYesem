import NeYesemCore
import SwiftUI
import UIKit

// v2 "Kuşbakışı Sofra" tokens (docs/design/SYSTEM.md §1, §3). Paper, ink and hairlines; one coral
// fill per screen; cobalt for selection, links, Chef and timers. No cards, gradients or shadows.
//
// Transition note: the v1 names (`card`, `well`, `tomato`, `saffron`, `plum`, `amber` …) are kept
// below as aliases that resolve to the v2 values, so every screen compiles and already looks flat
// before it is migrated. They are removed in SYSTEM.md §8.2 step 6 (cleanup). They are plain
// aliases rather than `@available(*, deprecated)` on purpose: ~900 call sites would flood the CI
// warning summary (`ios-summary.log`) and hide real compiler errors.

/// Raw light/dark pairs of the semantic colours. `Color` and `UIColor` (navigation/tab bar
/// appearance) are both built from these, so every hex lives in exactly one place.
enum Palette {
    static let paper = UIColor.dynamic(light: 0xF4F1EA, dark: 0x131210)
    static let raised = UIColor.dynamic(light: 0xECE7DD, dark: 0x1D1B18)
    static let ink = UIColor.dynamic(light: 0x191612, dark: 0xEEE9E0)
    /// Increase Contrast: secondary text resolves to `ink` (SYSTEM.md §4).
    static let inkSoft = UIColor.dynamic(light: 0x6A6359, dark: 0xA29B90, highContrastLight: 0x191612, highContrastDark: 0xEEE9E0)
    /// Increase Contrast: decorative hairlines resolve to `ruleStrong` (SYSTEM.md §4).
    static let rule = UIColor.dynamic(light: 0xD8D2C6, dark: 0x33302B, highContrastLight: 0x8A8378, highContrastDark: 0x77716A)
    static let ruleStrong = UIColor.dynamic(light: 0x8A8378, dark: 0x77716A)
    static let accent = UIColor.dynamic(light: 0xB8331E, dark: 0xF0674C)
    static let accentPressed = UIColor.dynamic(light: 0x962817, dark: 0xFF8A72)
    static let onAccent = UIColor.dynamic(light: 0xF4F1EA, dark: 0x131210)
    static let onInk = UIColor.dynamic(light: 0xF4F1EA, dark: 0x131210)
    static let cobalt = UIColor.dynamic(light: 0x24439A, dark: 0x93A9F2)
    static let olive = UIColor.dynamic(light: 0x4C6A27, dark: 0xA6C27A)
    static let mustard = UIColor.dynamic(light: 0x8A5E00, dark: 0xE6B847)
}

extension Color {
    // MARK: v2 semantic tokens (SYSTEM.md §1.1)

    /// Every screen background ("Kâğıt" / "Ocak").
    static let paper = Color(uiColor: Palette.paper)
    /// Object surfaces only: text field, sheet, selected plan, user chat message, skeleton ("Tezgâh").
    static let raised = Color(uiColor: Palette.raised)
    /// Primary text, headlines, filled match dot, secondary button border, toast fill.
    static let ink = Color(uiColor: Palette.ink)
    /// Secondary text, meta, kickers, placeholders, unselected tab/filter ("Kurşun").
    static let inkSoft = Color(uiColor: Palette.inkSoft)
    /// Decorative hairlines between rows/sections.
    static let rule = Color(uiColor: Palette.rule)
    /// Informational boundaries (≥ 3:1): field border, empty checkbox ring, placeholder plate, disabled fill.
    static let ruleStrong = Color(uiColor: Palette.ruleStrong)
    /// Coral ("Mercan"): primary button fill, "eksik", missing-dot ring, step quantities, destructive text.
    static let accent = Color(uiColor: Palette.accent)
    /// Pressed primary fill / pressed coral text.
    static let accentPressed = Color(uiColor: Palette.accentPressed)
    /// Label on an `accent` / `accentPressed` fill.
    static let onAccent = Color(uiColor: Palette.onAccent)
    /// Text on an `ink` fill (toast, offline strip).
    static let onInk = Color(uiColor: Palette.onInk)
    /// Links, text buttons, selection, focus, Chef, running timers. Never a fill.
    static let cobalt = Color(uiColor: Palette.cobalt)
    /// "Dolapta" / success: small text and glyphs only.
    static let olive = Color(uiColor: Palette.olive)
    /// Expiring soon ("yarın", "2 gün kaldı"): small text and glyphs only.
    static let mustard = Color(uiColor: Palette.mustard)

    // MARK: v1 aliases (resolve to v2 values; removed in the cleanup step)

    /// v1 card surface. Content has no container in v2, so this is `paper`.
    static var card: Color { paper }
    /// v1 quiet fill → `raised`.
    static var well: Color { raised }
    /// v1 main accent → `accent`.
    static var tomato: Color { accent }
    /// v1 deep tomato → `accentPressed`.
    static var tomatoDeep: Color { accentPressed }
    /// v1 label on tomato → `onAccent`.
    static var onTomato: Color { onAccent }
    /// v1 amber → `mustard`.
    static var amber: Color { mustard }
    /// v1 saffron measured 2.07:1 as text; it now resolves to the compliant `mustard`.
    static var saffron: Color { mustard }
    /// v1 plum (AI, special moments) → `cobalt`, the Chef's colour.
    static var plum: Color { cobalt }
    /// v1 shadow colour. Elevation is zero in v2, so every remaining `.shadow(color: .shadowTint…)`
    /// draws nothing.
    static var shadowTint: Color { .clear }

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor.dynamic(light: light, dark: dark))
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }

    /// Light/dark colour, with optional Increase Contrast variants.
    static func dynamic(
        light: UInt32,
        dark: UInt32,
        highContrastLight: UInt32? = nil,
        highContrastDark: UInt32? = nil
    ) -> UIColor {
        UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            if traits.accessibilityContrast == .high {
                if isDark, let highContrastDark { return UIColor(hex: highContrastDark) }
                if !isDark, let highContrastLight { return UIColor(hex: highContrastLight) }
            }
            return UIColor(hex: isDark ? dark : light)
        }
    }
}

extension RecipeCategory {
    /// Muted print tone per category (SYSTEM.md §1.2). Allowed uses: contents-list count,
    /// 2pt category stripe, category kicker word. Never a fill, gradient, icon tint or circle.
    var tint: Color {
        switch self {
        case .kahvalti: return Color(light: 0x8A5A0B, dark: 0xE0B061)
        case .corba: return Color(light: 0xA8401F, dark: 0xEE8B67)
        case .anaYemek: return Color(light: 0x8E3A2A, dark: 0xE39A85)
        case .salata: return Color(light: 0x46672A, dark: 0xA4C27F)
        case .makarna: return Color(light: 0x7E6410, dark: 0xD6B85C)
        case .atistirmalik: return Color(light: 0x6E4A7A, dark: 0xC3A2D0)
        case .tatli: return Color(light: 0x9A3D5C, dark: 0xEB9BB6)
        case .icecek: return Color(light: 0x25657A, dark: 0x86C0D2)
        }
    }

    /// v1 gradient partner. Removed from the UI in v2; resolves to `tint` until the cleanup step.
    var tintLight: Color { tint }

    /// v1 two-stop gradient. Gradient budget is zero in v2, so both stops are `tint` (a flat fill).
    var gradient: LinearGradient {
        LinearGradient(colors: [tint, tint], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var emoji: String {
        switch self {
        case .kahvalti: return "🍳"
        case .corba: return "🍲"
        case .anaYemek: return "🍛"
        case .salata: return "🥗"
        case .makarna: return "🍝"
        case .atistirmalik: return "🥨"
        case .tatli: return "🍰"
        case .icecek: return "🥤"
        }
    }
}

// MARK: - Space, radius

/// 4-pt spacing scale (SYSTEM.md §3.1). Only these values appear as padding/spacing.
enum Space {
    static let s1: CGFloat = 4
    static let s2: CGFloat = 8
    static let s3: CGFloat = 12
    static let s4: CGFloat = 16
    static let s5: CGFloat = 20
    static let s6: CGFloat = 24
    static let s8: CGFloat = 32
    static let s10: CGFloat = 40
    static let s12: CGFloat = 48
    static let s16: CGFloat = 64
}

/// Corner radii (SYSTEM.md §3.3). Square print by default; circles via `Circle()`.
enum Radius {
    /// Default for everything: images in rows, sections, strips.
    static let none: CGFloat = 0
    /// Buttons, text fields, stepper, plan option, user chat message, toast (continuous corners).
    static let control: CGFloat = 6
}

// MARK: - Theme

enum Theme {
    /// v1 card radius. Containers are an exception in v2, so objects that still use it get the
    /// `Radius.control` corner.
    static let cornerRadius: CGFloat = Radius.control
    /// v1 tile radius → square (`Radius.none`); plates are circles.
    static let tileRadius: CGFloat = Radius.none
    /// v1 button radius → `Radius.control`.
    static let buttonRadius: CGFloat = Radius.control

    /// v1 primary gradient. Flat `accent` in v2 (gradient budget zero).
    static let tomatoGradient = LinearGradient(
        colors: [Color.accent, Color.accent],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// v1 sunrise wash. Flat `accent` in v2 (gradient budget zero) until each screen drops it.
    static let sunriseGradient = LinearGradient(
        colors: [Color.accent, Color.accent],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Navigation and tab bars (SYSTEM.md §5.2, §5.3): Archivo large titles, SF Pro inline titles,
    /// `ink` text. iOS 17/18: `paper` bars with a `rule` hairline once scrolled. iOS 26: the system
    /// Liquid Glass background is left alone; only fonts and colours change.
    @MainActor
    static func applyAppearance() {
        ArchivoFont.verifyRegistration()

        let titleAttributes: [NSAttributedString.Key: Any] = [.foregroundColor: Palette.ink, .font: inlineTitleFont()]
        let largeTitleAttributes: [NSAttributedString.Key: Any] = [.foregroundColor: Palette.ink, .font: largeTitleFont()]

        let navigation = UINavigationBarAppearance()
        if #available(iOS 26, *) {
            navigation.configureWithDefaultBackground()
        } else {
            navigation.configureWithOpaqueBackground()
            navigation.backgroundColor = Palette.paper
            navigation.shadowColor = Palette.rule
        }
        navigation.largeTitleTextAttributes = largeTitleAttributes
        navigation.titleTextAttributes = titleAttributes
        UINavigationBar.appearance().standardAppearance = navigation
        UINavigationBar.appearance().compactAppearance = navigation

        let edge = UINavigationBarAppearance()
        edge.configureWithTransparentBackground()
        edge.largeTitleTextAttributes = largeTitleAttributes
        edge.titleTextAttributes = titleAttributes
        UINavigationBar.appearance().scrollEdgeAppearance = edge

        if #unavailable(iOS 26) {
            let tabBar = UITabBarAppearance()
            tabBar.configureWithOpaqueBackground()
            tabBar.backgroundColor = Palette.paper
            tabBar.shadowColor = Palette.rule
            UITabBar.appearance().standardAppearance = tabBar
            UITabBar.appearance().scrollEdgeAppearance = tabBar
        }
        UITabBar.appearance().unselectedItemTintColor = Palette.inkSoft
    }

    /// `title1` (Archivo Condensed ExtraBold 30, capped at 48) scaled like `.largeTitle`.
    @MainActor
    private static func largeTitleFont() -> UIFont {
        let metrics = UIFontMetrics(forTextStyle: .largeTitle)
        guard let archivo = UIFont(name: ArchivoFont.extraBold, size: 30) else {
            let fallback = UIFont.systemFont(ofSize: 30, weight: .heavy)
            return metrics.scaledFont(for: fallback, maximumPointSize: 48)
        }
        return metrics.scaledFont(for: archivo, maximumPointSize: 48)
    }

    /// SF Pro Semibold 17, scaled like `.headline`.
    @MainActor
    private static func inlineTitleFont() -> UIFont {
        UIFontMetrics(forTextStyle: .headline).scaledFont(for: UIFont.systemFont(ofSize: 17, weight: .semibold))
    }
}

// MARK: - Surfaces (v1 names, v2 bodies)

extension View {
    /// Plain `paper` behind scrolling screens and lists (no glow).
    func paperBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(Color.paper.ignoresSafeArea())
    }

    /// v1 card. Content has no container in v2 (SYSTEM.md §0.2), so this draws nothing; rows get
    /// their separation from `Rule` and spacing when each screen is migrated.
    func cardSurface(radius: CGFloat = Theme.cornerRadius) -> some View {
        self
    }

    /// v1 shadow. Elevation is zero in v2, so this draws nothing.
    func softShadow(strength: Double = 1) -> some View {
        self
    }
}

/// v1 backdrop; plain `paper` in v2.
struct PaperBackdrop: View {
    var body: some View {
        Color.paper
    }
}
