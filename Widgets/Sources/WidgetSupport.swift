import SwiftUI
import UIKit
import WidgetKit

// The extension cannot see the app's Theme.swift, so the few colours the widgets use are
// mirrored here with the same light/dark values.

extension Color {
    static let wPaper = Color(widgetLight: 0xFBF6EE, dark: 0x17110E)
    static let wCard = Color(widgetLight: 0xFFFFFF, dark: 0x251C17)
    static let wWell = Color(widgetLight: 0xF4ECE0, dark: 0x33271F)
    static let wInk = Color(widgetLight: 0x2B1F19, dark: 0xF8EFE5)
    static let wInkSoft = Color(widgetLight: 0x76655A, dark: 0xBBA999)
    static let wRule = Color(widgetLight: 0xECE1D3, dark: 0x3B2E26)
    static let wTomato = Color(widgetLight: 0xC8432A, dark: 0xFF7656)
    static let wOlive = Color(widgetLight: 0x3C7A38, dark: 0x82C873)
    static let wAmber = Color(widgetLight: 0xA65C0A, dark: 0xF3B04A)
    static let wSaffron = Color(widgetLight: 0xE3A21A, dark: 0xF6C04F)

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

    static func gradient(_ key: String) -> LinearGradient {
        let pair: (UInt32, UInt32)
        switch key {
        case "kahvalti": pair = (0xF2C14E, 0xC7820E)
        case "corba": pair = (0xF08A4B, 0xC94A26)
        case "ana_yemek": pair = (0xD9663F, 0x9E3B22)
        case "salata": pair = (0x8DBF4F, 0x3F8040)
        case "makarna": pair = (0xE8B94A, 0xB07A12)
        case "atistirmalik": pair = (0xB873C4, 0x7A3D8C)
        case "tatli": pair = (0xF08BA8, 0xB8436E)
        case "icecek": pair = (0x5BB8C9, 0x23798F)
        default: pair = (0xF08A4B, 0xC8432A)
        }
        return LinearGradient(
            colors: [Color(widgetLight: pair.0, dark: pair.0), Color(widgetLight: pair.1, dark: pair.1)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

/// Recipe picture: the JPEG the app exported to the App Group, else the category gradient + emoji.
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
                        WidgetCategoryStyle.gradient(recipe.categoryKey)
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
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(0.6)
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
                .font(.system(.subheadline, design: .serif, weight: .semibold))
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
