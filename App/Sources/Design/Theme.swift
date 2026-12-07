import NeYesemCore
import SwiftUI
import UIKit

// Warm, appetizing visual language: cream "kitchen paper" backgrounds, espresso ink, and a small
// pantry of food accents (tomato, saffron, olive, eggplant). Dark mode uses warm browns instead
// of pure black. Display titles use the serif design (New York) for a cookbook feel.
// Every text colour stays ≥ 4.5:1 on its surface. Rationale: docs/DESIGN.md.

extension Color {
    /// Screen background (warm cream / dark roast).
    static let paper = Color(light: 0xFBF6EE, dark: 0x17110E)
    /// Cards and list rows.
    static let card = Color(light: 0xFFFFFF, dark: 0x251C17)
    /// Quiet filled surfaces inside cards (inputs, chips, segmented tracks).
    static let well = Color(light: 0xF4ECE0, dark: 0x33271F)
    /// Primary text (espresso).
    static let ink = Color(light: 0x2B1F19, dark: 0xF8EFE5)
    /// Secondary text.
    static let inkSoft = Color(light: 0x76655A, dark: 0xBBA999)
    /// Hairlines.
    static let rule = Color(light: 0xECE1D3, dark: 0x3B2E26)
    /// Main accent (ripe tomato): primary actions and "missing".
    static let tomato = Color(light: 0xC8432A, dark: 0xFF7656)
    /// Deeper end of the tomato gradient.
    static let tomatoDeep = Color(light: 0xA3301C, dark: 0xE2502F)
    /// Text and icons placed on `tomato`.
    static let onTomato = Color(light: 0xFFFFFF, dark: 0x17110E)
    /// "In your pantry", success (olive).
    static let olive = Color(light: 0x3C7A38, dark: 0x82C873)
    /// Small highlights (AI label, waiting days).
    static let amber = Color(light: 0xA65C0A, dark: 0xF3B04A)
    /// Saffron / turmeric: warm highlight for time and freshness.
    static let saffron = Color(light: 0xE3A21A, dark: 0xF6C04F)
    /// Eggplant / plum: AI and special moments.
    static let plum = Color(light: 0x7A3D6C, dark: 0xD394C4)
    /// Colour used for soft card shadows (warm brown, never grey).
    static let shadowTint = Color(light: 0x6B3E1E, dark: 0x000000)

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
    /// Food-like colour per category (symbols, chips, section headers, fallbacks).
    var tint: Color {
        switch self {
        case .kahvalti: return Color(light: 0xC7820E, dark: 0xF2B544)
        case .corba: return Color(light: 0xC94A26, dark: 0xF5865E)
        case .anaYemek: return Color(light: 0x9E3B22, dark: 0xE38664)
        case .salata: return Color(light: 0x3F8040, dark: 0x7FCB7C)
        case .makarna: return Color(light: 0xB07A12, dark: 0xE5B24E)
        case .atistirmalik: return Color(light: 0x7A3D8C, dark: 0xC496DE)
        case .tatli: return Color(light: 0xB8436E, dark: 0xF08DB0)
        case .icecek: return Color(light: 0x23798F, dark: 0x6CC3D9)
        }
    }

    /// Lighter partner of `tint`, for two-stop gradients.
    var tintLight: Color {
        switch self {
        case .kahvalti: return Color(light: 0xF2C14E, dark: 0xF7CF73)
        case .corba: return Color(light: 0xF08A4B, dark: 0xF9A47E)
        case .anaYemek: return Color(light: 0xD9663F, dark: 0xF0A283)
        case .salata: return Color(light: 0x8DBF4F, dark: 0xA8DE8E)
        case .makarna: return Color(light: 0xE8B94A, dark: 0xF3CD7A)
        case .atistirmalik: return Color(light: 0xB873C4, dark: 0xD9B3EA)
        case .tatli: return Color(light: 0xF08BA8, dark: 0xF6B3CB)
        case .icecek: return Color(light: 0x5BB8C9, dark: 0x9AD9E7)
        }
    }

    var gradient: LinearGradient {
        LinearGradient(colors: [tintLight, tint], startPoint: .topLeading, endPoint: .bottomTrailing)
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

extension Font {
    /// Display titles in the serif design. The point size picks the closest text style, so
    /// titles follow Dynamic Type.
    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(textStyle(for: size), design: .serif, weight: weight)
    }

    /// Numbers and friendly labels in the rounded design.
    static func rounded(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .rounded, weight: weight)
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
    static let cornerRadius: CGFloat = 20
    static let tileRadius: CGFloat = 12
    static let buttonRadius: CGFloat = 16

    /// Primary call-to-action gradient (tomato → deep tomato).
    static let tomatoGradient = LinearGradient(
        colors: [Color.tomato, Color.tomatoDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Warm sunrise wash used behind heroes and highlights.
    static let sunriseGradient = LinearGradient(
        colors: [Color.saffron, Color.tomato],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Navigation bars stay system-provided (Liquid Glass on iOS 26); colours and serif titles only.
    @MainActor
    static func applyAppearance() {
        let ink = UIColor(Color.ink)
        let navigation = UINavigationBarAppearance()
        navigation.configureWithDefaultBackground()
        navigation.largeTitleTextAttributes = [.foregroundColor: ink, .font: serifFont(.largeTitle)]
        navigation.titleTextAttributes = [.foregroundColor: ink, .font: serifFont(.headline)]
        UINavigationBar.appearance().standardAppearance = navigation
        UINavigationBar.appearance().compactAppearance = navigation

        let edge = UINavigationBarAppearance()
        edge.configureWithTransparentBackground()
        edge.largeTitleTextAttributes = navigation.largeTitleTextAttributes
        edge.titleTextAttributes = navigation.titleTextAttributes
        UINavigationBar.appearance().scrollEdgeAppearance = edge

        UITabBar.appearance().unselectedItemTintColor = UIColor(Color.inkSoft)
    }

    /// Bold serif system font for a text style; falls back to the plain bold system font.
    @MainActor
    private static func serifFont(_ style: UIFont.TextStyle) -> UIFont {
        let base = UIFont.preferredFont(forTextStyle: style)
        guard let serif = base.fontDescriptor.withDesign(.serif),
              let bold = serif.withSymbolicTraits(.traitBold) else {
            return UIFont.systemFont(ofSize: base.pointSize, weight: .bold)
        }
        return UIFont(descriptor: bold, size: base.pointSize)
    }
}

// MARK: - Surfaces

extension View {
    /// Warm cream background for scrolling screens and lists, with a soft saffron glow at the top.
    func paperBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(PaperBackdrop().ignoresSafeArea())
    }

    /// Card: white fill, continuous corners, soft layered warm shadow, hairline border.
    func cardSurface(radius: CGFloat = Theme.cornerRadius) -> some View {
        background(Color.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.rule.opacity(0.7), lineWidth: 0.5)
            )
            .softShadow()
    }

    /// Two stacked shadows (contact + ambient) read as natural depth rather than a grey halo.
    func softShadow(strength: Double = 1) -> some View {
        shadow(color: Color.shadowTint.opacity(0.05 * strength), radius: 1.5, x: 0, y: 1)
            .shadow(color: Color.shadowTint.opacity(0.09 * strength), radius: 14, x: 0, y: 8)
    }
}

/// Paper colour plus a faint warm glow; cheap (no blur), safe behind long lists.
struct PaperBackdrop: View {
    var body: some View {
        ZStack(alignment: .top) {
            Color.paper
            LinearGradient(
                colors: [Color.saffron.opacity(0.12), Color.tomato.opacity(0.03), Color.clear],
                startPoint: .top,
                endPoint: .center
            )
        }
    }
}

// MARK: - Buttons

/// Full-width primary action: glossy gradient with a coloured shadow and a springy press.
struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = .tomato
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous)
        return configuration.label
            .font(.system(.headline, design: .rounded, weight: .bold))
            .foregroundStyle(color == .tomato ? Color.onTomato : Color.paper)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background {
                shape.fill(color)
                    .overlay(
                        shape.fill(LinearGradient(
                            colors: [Color.white.opacity(0.22), Color.black.opacity(0.08)],
                            startPoint: .top,
                            endPoint: .bottom
                        ))
                    )
            }
            .shadow(color: color.opacity(isEnabled ? 0.32 : 0), radius: 12, x: 0, y: 6)
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Quiet secondary action on a tinted well.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded, weight: .semibold))
            .foregroundStyle(Color.tomato.opacity(isEnabled ? 1 : 0.4))
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Color.tomato.opacity(configuration.isPressed ? 0.18 : 0.11),
                        in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Cards that navigate: gentle spring scale on press (dim only when Reduce Motion is on).
struct PressableCardStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
