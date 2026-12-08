import SwiftUI
import UIKit
import WidgetKit

// The extension cannot see the app's Theme.swift, so the few colours the widgets use are
// mirrored here with the same light/dark values (docs/design/SYSTEM.md §1.1, v2 palette).
// v1 names are kept until the widget screens are migrated: card → paper, well → raised,
// tomato → accent, amber/saffron → mustard.

extension Color {
    static let wPaper = Color(widgetLight: 0xF4F1EA, dark: 0x131210)
    static let wCard = Color(widgetLight: 0xF4F1EA, dark: 0x131210)
    static let wWell = Color(widgetLight: 0xECE7DD, dark: 0x1D1B18)
    static let wInk = Color(widgetLight: 0x191612, dark: 0xEEE9E0)
    static let wInkSoft = Color(widgetLight: 0x6A6359, dark: 0xA29B90)
    static let wRule = Color(widgetLight: 0xD8D2C6, dark: 0x33302B)
    static let wTomato = Color(widgetLight: 0xB8331E, dark: 0xF0674C)
    static let wOlive = Color(widgetLight: 0x4C6A27, dark: 0xA6C27A)
    static let wAmber = Color(widgetLight: 0x8A5E00, dark: 0xE6B847)
    static let wSaffron = Color(widgetLight: 0x8A5E00, dark: 0xE6B847)
    static let wCobalt = Color(widgetLight: 0x24439A, dark: 0x93A9F2)

    init(widgetLight light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

/// Archivo Condensed for headlines and numerals (bundled with the extension through
/// `UIAppFonts`, like the app's Typography.swift); condensed SF Pro if the faces did not register.
enum WidgetType {
    static let extraBold = "ArchivoCondensed-ExtraBold"
    static let semiBold = "ArchivoCondensed-SemiBold"
    static let isAvailable: Bool =
        UIFont(name: extraBold, size: 12) != nil && UIFont(name: semiBold, size: 12) != nil

    /// Recipe titles and big words.
    static func headline(_ size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        archivo(extraBold, size, style)
    }

    /// Counts, minutes, day badges.
    static func numeral(_ size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        archivo(semiBold, size, style)
    }

    private static func archivo(_ name: String, _ size: CGFloat, _ style: Font.TextStyle) -> Font {
        guard isAvailable else {
            return Font.system(style, weight: name == semiBold ? .semibold : .heavy).width(.condensed)
        }
        return Font.custom(name, size: size, relativeTo: style)
    }
}

/// Category look without NeYesemCore: keyed by `RecipeCategory.rawValue`.
enum WidgetCategoryStyle {
    static func emoji(_ key: String) -> String {
        switch key {
        case "kahvalti": return "🍳"
        case "corba": return "🍲"
        case "ana_yemek": return "🍛"
        case "salata": return "🥗"
        case "makarna": return "🍝"
        case "atistirmalik": return "🥨"
        case "tatli": return "🍰"
        case "icecek": return "🥤"
        default: return "🍽️"
        }
    }

}

/// Recipe picture: the JPEG the app exported to the App Group, else a flat `raised` plate + emoji
/// (v2 has no gradients).
struct WidgetRecipeArt: View {
    let recipe: WidgetRecipe
    var cornerRadius: CGFloat = 14

    var body: some View {
        Color.clear
            .overlay {
                if let image = Self.image(for: recipe) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        Color.wWell
                        Text(WidgetCategoryStyle.emoji(recipe.categoryKey))
                            .font(.system(size: 34))
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .accessibilityHidden(true)
    }

    private static func image(for recipe: WidgetRecipe) -> UIImage? {
        guard let name = recipe.artFileName, let url = WidgetSharedStorage.artURL(name) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }
}

/// Small uppercase heading used at the top of every widget.
struct WidgetEyebrow: View {
    let text: String
    let symbol: String
    var tint: Color = .wTomato

    var body: some View {
        Label {
            Text(text.uppercased(with: Locale(identifier: "tr_TR")))
                .font(.system(size: 10, weight: .semibold))
                .tracking(1)
                .lineLimit(1)
        } icon: {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
        }
        .labelStyle(.titleAndIcon)
        .foregroundStyle(tint)
    }
}

/// Friendly message when there is nothing to show yet.
struct WidgetEmptyMessage: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color.wTomato)
            Text(title)
                .font(WidgetType.headline(17, relativeTo: .subheadline))
                .foregroundStyle(Color.wInk)
                .lineLimit(2)
            Text(message)
                .font(.caption2)
                .foregroundStyle(Color.wInkSoft)
                .lineLimit(3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Calendar days until a date (negative once passed), counted in the device time zone.
enum WidgetDays {
    static func left(until date: Date, now: Date) -> Int {
        let calendar = Calendar.current
        let from = calendar.startOfDay(for: now)
        let to = calendar.startOfDay(for: date)
        return calendar.dateComponents([.day], from: from, to: to).day ?? 0
    }

    static func badge(_ days: Int) -> String {
        switch days {
        case ..<0: return "Geçti"
        case 0: return "Bugün"
        case 1: return "Yarın"
        default: return "\(days) gün"
        }
    }

    static func tint(_ days: Int) -> Color {
        switch days {
        case ..<1: return .wTomato
        case 1...2: return .wAmber
        default: return .wOlive
        }
    }

    /// Next few midnights, so "Yarın" becomes "Bugün" without the app running.
    static func upcomingMidnights(after now: Date, count: Int) -> [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        return (1...max(count, 1)).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
    }
}

/// Reads the shared snapshot; previews and the widget gallery fall back to sample content.
enum WidgetSnapshotSource {
    static func current() -> WidgetSnapshot {
        WidgetSharedStorage.loadSnapshot() ?? .empty
    }

    static let sample = WidgetSnapshot(
        version: WidgetSnapshot.currentVersion,
        generatedAt: Date(),
        suggestions: [
            WidgetRecipe(id: "menemen", title: "Menemen", minutes: 20, categoryKey: "kahvalti",
                         categoryName: "Kahvaltı", missingCount: 0, artFileName: nil),
            WidgetRecipe(id: "mercimek-corbasi", title: "Mercimek Çorbası", minutes: 35, categoryKey: "corba",
                         categoryName: "Çorba", missingCount: 1, artFileName: nil),
        ],
        expiring: [
            WidgetPantryItem(id: "1", name: "Yoğurt", symbolName: "drop", expiresAt: Date()),
            WidgetPantryItem(id: "2", name: "Domates", symbolName: "carrot", expiresAt: Date().addingTimeInterval(86_400)),
            WidgetPantryItem(id: "3", name: "Tavuk", symbolName: "fork.knife", expiresAt: Date().addingTimeInterval(3 * 86_400)),
        ],
        shopping: [
            WidgetShoppingItem(id: "a", name: "Süt", detail: "1 L"),
            WidgetShoppingItem(id: "b", name: "Yumurta", detail: "10 adet"),
            WidgetShoppingItem(id: "c", name: "Maydanoz", detail: nil),
        ],
        shoppingPendingCount: 3
    )
}

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    /// Which suggestion to feature (rotates through the day).
    var suggestionIndex: Int = 0
}
