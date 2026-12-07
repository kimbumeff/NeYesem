import NeYesemCore
import SwiftUI
import UIKit

// Native, restrained visual language: SF Pro, warm-neutral grouped backgrounds, white cards
// without heavy shadows, one paprika accent used sparingly, green for "you have it", and small
// tinted category icons (Settings/Reminders style). Every text colour is ≥ 4.5:1 on its surface.
// Rationale: docs/DESIGN.md.

extension Color {
    /// Screen background (grouped background, warm neutral).
    static let paper = Color(light: 0xF5F4F1, dark: 0x111110)
    /// Cards and list rows.
    static let card = Color(light: 0xFFFFFF, dark: 0x1C1C1A)
    /// Quiet filled surfaces inside cards (inputs, chips, segmented tracks).
    static let well = Color(light: 0xEFEDE8, dark: 0x262523)
    /// Primary text.
    static let ink = Color(light: 0x1C1B19, dark: 0xF4F2EE)
    /// Secondary text.
    static let inkSoft = Color(light: 0x6B6761, dark: 0xA19D96)
    /// Hairlines.
    static let rule = Color(light: 0xE5E2DC, dark: 0x2E2D2A)
    /// The one accent (paprika): primary actions and "missing". Name kept for existing call sites.
    static let tomato = Color(light: 0xBF3F28, dark: 0xFF6A4A)
    /// Text and icons placed on `tomato`.
    static let onTomato = Color(light: 0xFFFFFF, dark: 0x111110)
    /// "In your pantry", success.
    static let olive = Color(light: 0x2D7A4E, dark: 0x5BC38A)
    /// Small highlights (AI label, waiting days).
    static let amber = Color(light: 0xA65C0A, dark: 0xF0A43A)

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
    /// Muted, food-like tones for the small category icons (symbol on a 14 % tint).
    var tint: Color {
        switch self {
        case .kahvalti: return Color(light: 0xB7791F, dark: 0xE0A54A)
        case .corba: return Color(light: 0xC2502E, dark: 0xF0805E)
        case .anaYemek: return Color(light: 0x9C4A2F, dark: 0xD98262)
        case .salata: return Color(light: 0x3B8250, dark: 0x6CC48A)
        case .makarna: return Color(light: 0xA87418, dark: 0xD9A64A)
        case .atistirmalik: return Color(light: 0x6F55B5, dark: 0xA690E6)
        case .tatli: return Color(light: 0xB84870, dark: 0xE786A8)
        case .icecek: return Color(light: 0x2A7D96, dark: 0x6BBCD6)
        }
    }
}

extension Font {
    /// Titles in SF Pro. The point size picks the closest text style, so titles follow
    /// Dynamic Type.
    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(textStyle(for: size), design: .default, weight: weight)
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
    static let eyebrow = Font.system(.footnote, weight: .semibold)
}

enum Theme {
    static let cornerRadius: CGFloat = 16
    static let tileRadius: CGFloat = 10
    static let buttonRadius: CGFloat = 14

    /// Navigation bars stay fully system-provided (Liquid Glass on iOS 26); only colours are set.
    @MainActor
    static func applyAppearance() {
        let ink = UIColor(Color.ink)
        let navigation = UINavigationBarAppearance()
        navigation.configureWithDefaultBackground()
        navigation.largeTitleTextAttributes = [.foregroundColor: ink]
        navigation.titleTextAttributes = [.foregroundColor: ink]
        UINavigationBar.appearance().standardAppearance = navigation
        UINavigationBar.appearance().compactAppearance = navigation

        let edge = UINavigationBarAppearance()
        edge.configureWithTransparentBackground()
        edge.largeTitleTextAttributes = navigation.largeTitleTextAttributes
        edge.titleTextAttributes = navigation.titleTextAttributes
        UINavigationBar.appearance().scrollEdgeAppearance = edge
    }
}

// MARK: - Surfaces

extension View {
    /// Grouped background for scrolling screens and lists.
    func paperBackground() -> some View {
        scrollContentBackground(.hidden)
            .background(Color.paper.ignoresSafeArea())
    }

    /// Plain card: white fill, continuous corners, a hairline in dark mode only.
    func cardSurface(radius: CGFloat = Theme.cornerRadius) -> some View {
        background(Color.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.rule.opacity(0.6), lineWidth: 0.5)
            )
    }
}

// MARK: - Buttons

/// Full-width primary action: paprika by default.
struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = .tomato
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(color == .tomato ? Color.onTomato : Color.paper)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(color, in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.4)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Quiet secondary action on a filled well.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color.tomato.opacity(isEnabled ? 1 : 0.4))
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Color.tomato.opacity(configuration.isPressed ? 0.16 : 0.1),
                        in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Cards that navigate: subtle dim on press, no bounce.
struct PressableCardStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
