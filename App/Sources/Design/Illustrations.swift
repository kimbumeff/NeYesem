import NeYesemCore
import SwiftUI
import UIKit

/// Bundled flat illustrations (Assets.xcassets/Illustrations). Recipes use `recipe-<id>`,
/// pantry items `ing-<slug>`. Anything without artwork (AI recipes, rare items) falls back
/// to the category symbol.
@MainActor
enum Illustration {
    /// Pantry names that share another item's artwork.
    private static let ingredientAliases: [String: String] = [
        "tavuk-gogsu": "tavuk",
        "tavuk-baget": "tavuk-but",
        "kirmizi-biber": "biber",
        "dolmalik-biber": "biber",
        "yesil-biber": "sivri-biber",
        "cherry-domates": "domates",
        "zeytin-yagi": "zeytinyagi",
        "aycicek-yagi": "sivi-yag",
        "beyaz-un": "un",
        "toz-seker": "seker",
        "kasar": "kasar-peyniri",
        "mercimek": "kirmizi-mercimek",
        "spagetti": "makarna",
        "penne": "makarna",
        "pilavlik-bulgur": "bulgur",
        "baldo-pirinc": "pirinc",
    ]

    static func recipe(_ recipe: Recipe) -> String? {
        existing("recipe-\(recipe.id)")
    }

    static func ingredient(_ normalizedName: String) -> String? {
        let key = slug(normalizedName)
        return existing("ing-\(ingredientAliases[key] ?? key)")
    }

    /// "kırmızı mercimek" → "kirmizi-mercimek"
    nonisolated static func slug(_ text: String) -> String {
        let map: [Character: String] = ["ç": "c", "ğ": "g", "ı": "i", "İ": "i", "ö": "o", "ş": "s", "ü": "u", "â": "a", "î": "i", "û": "u"]
        let ascii = text.lowercased(with: Locale(identifier: "tr_TR")).map { map[$0] ?? String($0) }.joined()
        let parts = ascii.split { !($0.isLetter || $0.isNumber) }
        return parts.joined(separator: "-")
    }

    private static var cache: [String: Bool] = [:]

    private static func existing(_ name: String) -> String? {
        if let known = cache[name] { return known ? name : nil }
        let found = UIImage(named: name) != nil
        cache[name] = found
        return found ? name : nil
    }
}

/// Illustration clipped to a rounded tile. The artwork carries its own cream paper background,
/// so it reads as a small print on both light and dark surfaces.
struct IllustrationTile: View {
    let name: String
    var cornerRadius: CGFloat = 12

    var body: some View {
        // Color.clear takes the size the caller proposes; the fill image is then cropped to it,
        // so `.frame(height:)` outside actually bounds the artwork.
        Color.clear
            .overlay {
                Image(name)
                    .resizable()
                    .scaledToFill()
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.black.opacity(0.06), lineWidth: 0.5)
            )
            .accessibilityHidden(true)
    }
}

/// Square pantry icon: illustration when we have one, otherwise the food-category symbol.
struct IngredientThumbnail: View {
    let normalizedName: String
    let category: FoodCategory
    var size: CGFloat = 36

    var body: some View {
        Group {
            if let name = Illustration.ingredient(normalizedName) {
                IllustrationTile(name: name, cornerRadius: size * 0.26)
            } else {
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .fill(Color.well)
                    .overlay {
                        Image(systemName: category.symbolName)
                            .font(.system(size: size * 0.42, weight: .medium))
                            .foregroundStyle(Color.inkSoft)
                    }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
