import NeYesemCore
import SwiftUI
import UIKit

// "Taze mutfak" visual language (UI/UX Pro Max: Recipe & Cooking App → Claymorphism + Vibrant &
// Block-based, warm food tones). Cream background, white "clay" cards with soft double shadows,
// a paprika accent for actions, a fresh herb green for "you have it", amber for highlights, and
// SF Rounded type. Every text colour is measured at ≥ 4.5:1 on its surface in light and dark.
// Full rationale: docs/DESIGN.md.

extension Color {
    /// Screen background: warm cream.
    static let paper = Color(light: 0xFFF7EC, dark: 0x15110E)
    /// Raised "clay" surfaces: cards, list rows.
    static let card = Color(light: 0xFFFFFF, dark: 0x221C18)
    /// Quiet filled surfaces inside cards (inputs, chips, stat tiles).
    static let well = Color(light: 0xFBEFE0, dark: 0x2C2520)
    /// Primary text. 16:1 on paper.
    static let ink = Color(light: 0x231A15, dark: 0xF8EFE5)
    /// Secondary text. ≥ 6:1 on paper and card.
    static let inkSoft = Color(light: 0x6A5D53, dark: 0xB8AB9F)
    /// Hairlines between surfaces.
    static let rule = Color(light: 0xF0E2D0, dark: 0x352D27)
    /// Brand accent (paprika): actions and "missing". Name kept for the existing call sites.
    static let tomato = Color(light: 0xC2410C, dark: 0xFF7A45)
    /// Text and icons placed on `tomato`.
    static let onTomato = Color(light: 0xFFFFFF, dark: 0x15110E)
    /// Fresh herb green: "in your pantry", success.
    static let olive = Color(light: 0x2E7D4F, dark: 0x5FC28C)
    /// Warm highlight for badges and small accents.
    static let amber = Color(light: 0xB45309, dark: 0xF5A524)
    /// Soft shadow colour for clay surfaces.
    static let shadow = Color(light: 0x7A3E12, dark: 0x000000)

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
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
}

extension RecipeCategory {
    /// Vibrant, food-like block colours. White icons on them stay ≥ 3:1 (graphics contrast).
    var tint: Color {
        switch self {
        case .kahvalti: return Color(light: 0xD97706, dark: 0xB86305)
        case .corba: return Color(light: 0xC2410C, dark: 0xA8380A)
        case .anaYemek: return Color(light: 0x9A3412, dark: 0x8A2F10)
        case .salata: return Color(light: 0x15803D, dark: 0x13703A)
        case .makarna: return Color(light: 0xA16207, dark: 0x8E5606)
        case .atistirmalik: return Color(light: 0x7C3AED, dark: 0x6D32D2)
        case .tatli: return Color(light: 0xDB2777, dark: 0xBE2167)
        case .icecek: return Color(light: 0x0E7490, dark: 0x0C6680)
        }
    }
}

extension Font {
    /// Friendly rounded display type (SF Rounded). The point size picks the closest text style,
    /// so titles grow with the user's Dynamic Type setting.
    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(textStyle(for: size), design: .rounded, weight: weight)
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

    /// Small label used above sections.
    static let eyebrow = Font.system(.footnote, design: .rounded, weight: .bold)
}

enum Theme {
    /// Clay cards: generous rounding.
    static let cornerRadius: CGFloat = 24
    /// Inner tiles and thumbnails (cornerRadius minus the usual 8–12 pt padding).
    static let tileRadius: CGFloat = 16
    static let buttonRadius: CGFloat = 18

    /// Rounded navigation titles, applied once at launch. Bar backgrounds stay system-provided
    /// (transparent over cream, Liquid Glass on iOS 26) so the platform look is preserved.
    @MainActor
    static func applyAppearance() {
        let ink = UIColor(Color.ink)
        let largeFont = UIFont.systemFont(ofSize: 34, weight: .heavy).withDesign(.rounded)
        let inlineFont = UIFont.systemFont(ofSize: 17, weight: .bold).withDesign(.rounded)

        let navigation = UINavigationBarAppearance()
        navigation.configureWithDefaultBackground()
        navigation.largeTitleTextAttributes = [.font: largeFont, .foregroundColor: ink]
        navigation.titleTextAttributes = [.font: inlineFont, .foregroundColor: ink]
        UINavigationBar.appearance().standardAppearance = navigation
        UINavigationBar.appearance().compactAppearance = navigation

        let edge = UINavigationBarAppearance()
        edge.configureWithTransparentBackground()
        edge.largeTitleTextAttributes = navigation.largeTitleTextAttributes
        edge.titleTextAttributes = navigation.titleTextAttributes
        UINavigationBar.appearance().scrollEdgeAppearance = edge
    }
}

extension UIFont {
    func withDesign(_ design: UIFontDescriptor.SystemDesign) -> UIFont {
        guard let descriptor = fontDescriptor.withDesign(design) else { return self }
        return UIFont(descriptor: descriptor, size: pointSize)
    }
}

// MARK: - Surfaces

extension View {
    /// Cream background for scrolling screens and lists.
    func paperBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(Color.paper.ignoresSafeArea())
    }

    /// Raised "clay" card: white fill, hairline, and a soft double shadow (ambient + contact).
    func cardSurface(radius: CGFloat = Theme.cornerRadius) -> some View {
        background(Color.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.rule, lineWidth: 1)
            )
            .clayShadow()
    }

    /// Soft two-layer shadow used by cards and primary buttons.
    func clayShadow() -> some View {
        shadow(color: Color.shadow.opacity(0.07), radius: 14, x: 0, y: 8)
            .shadow(color: Color.shadow.opacity(0.05), radius: 2, x: 0, y: 1)
    }
}

// MARK: - Buttons

/// Full-width primary action: paprika by default, with a tactile press.
struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = .tomato
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded, weight: .bold))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(color, in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.9 : 1) : 0.4)
            .clayShadow()
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.18), value: configuration.isPressed)
    }

    /// Paprika keeps its dedicated "on" colour; ink, green and others use the paper colour.
    private var foreground: Color { color == .tomato ? .onTomato : .paper }
}

/// Outlined secondary action.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded, weight: .semibold))
            .foregroundStyle(Color.ink.opacity(isEnabled ? 1 : 0.35))
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Color.card, in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous)
                    .strokeBorder(Color.rule, lineWidth: 1.5)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.18), value: configuration.isPressed)
    }
}

/// Cards that navigate: slight press feedback instead of the default highlight.
struct PressableCardStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.18), value: configuration.isPressed)
    }
}
