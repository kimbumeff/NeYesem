import NeYesemCore
import SwiftUI
import UIKit

// "Mutfak defteri" visual language: warm paper, ink-dark text, serif headings (New York),
// a tomato accent for actions and an olive green for "you have it". No gradients, no sparkles.

extension Color {
    /// Screen background: warm paper.
    static let paper = Color(light: 0xF5EFE4, dark: 0x171412)
    /// Raised surfaces: cards, list rows.
    static let card = Color(light: 0xFFFBF4, dark: 0x231F1B)
    /// Primary text and the main dark surface.
    static let ink = Color(light: 0x2B241F, dark: 0xF3EBDF)
    /// Secondary text.
    static let inkSoft = Color(light: 0x6B5F54, dark: 0xA89A8B)
    /// Hairlines between surfaces.
    static let rule = Color(light: 0xE4DACB, dark: 0x3A332D)
    /// Actions and "missing".
    static let tomato = Color(light: 0xC2412B, dark: 0xE8684F)
    /// "In your pantry".
    static let olive = Color(light: 0x5B6B33, dark: 0xA3B477)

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
    /// Earthy, food-like tones; each category is recognisable at a glance.
    var tint: Color {
        switch self {
        case .kahvalti: return Color(light: 0xD79A2B, dark: 0xC58B22)
        case .corba: return Color(light: 0xB5452C, dark: 0xA83F28)
        case .anaYemek: return Color(light: 0x8E4A2F, dark: 0x9A5536)
        case .salata: return Color(light: 0x5F7236, dark: 0x6E8240)
        case .makarna: return Color(light: 0xC79A4E, dark: 0xB88B42)
        case .atistirmalik: return Color(light: 0x7A4B5C, dark: 0x8A5A6B)
        case .tatli: return Color(light: 0xC37E6E, dark: 0xB57264)
        case .icecek: return Color(light: 0x4A7470, dark: 0x55827D)
        }
    }
}

extension Font {
    /// Editorial serif for titles (New York on iOS). The point size picks the closest text style,
    /// so titles grow with the user's Dynamic Type setting.
    static func display(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(textStyle(for: size), design: .serif, weight: weight)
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

    /// Small uppercase label used above sections.
    static let eyebrow = Font.system(.caption, weight: .semibold).width(.expanded)
}

enum Theme {
    static let cornerRadius: CGFloat = 18
    static let tileRadius: CGFloat = 12

    /// Serif navigation titles, applied once at launch. Bar backgrounds stay system-provided
    /// (transparent over paper, Liquid Glass on iOS 26) so the platform look is preserved.
    @MainActor
    static func applyAppearance() {
        let ink = UIColor(Color.ink)
        let largeFont = UIFont.systemFont(ofSize: 34, weight: .bold).withDesign(.serif)
        let inlineFont = UIFont.systemFont(ofSize: 17, weight: .semibold).withDesign(.serif)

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
    /// Paper background for scrolling screens and lists.
    func paperBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(Color.paper.ignoresSafeArea())
    }

    /// Raised card on paper: soft fill plus a hairline, no heavy shadow.
    func cardSurface(radius: CGFloat = Theme.cornerRadius) -> some View {
        background(Color.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.rule, lineWidth: 1)
            )
    }
}

// MARK: - Buttons

/// Full-width, ink-dark primary action with a tactile press.
struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = .ink

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color.paper)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(color, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(configuration.isPressed ? 0.88 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Outlined secondary action.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color.ink.opacity(isEnabled ? 1 : 0.35))
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.rule, lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Cards that navigate: slight press feedback instead of the default highlight.
struct PressableCardStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
