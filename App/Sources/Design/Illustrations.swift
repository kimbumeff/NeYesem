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
        "kapya": "kapya-biber",
        "carliston": "carliston-biber",
        "aci-biber": "sivri-biber",
        "salkim-domates": "domates",
        "ceri-domates": "domates",
        "beyaz-lahana": "lahana",
        "kara-lahana": "lahana",
        "mor-lahana": "kirmizi-lahana",
        "kirmizi-sogan": "mor-sogan",
        "kirmizi-pancar": "pancar",
        "kirmizi-turp": "turp",
        "sap-kereviz": "kereviz",
        "kereviz-sapi": "kereviz",
        "taze-bakla": "bakla",
        "taze-bezelye": "bezelye",
        "balkabagi": "bal-kabagi",
        "kirmizi-elma": "elma",
        "yesil-elma": "elma",
        "siyah-uzum": "uzum",
        "kuru-uzum": "uzum",
        "mandalin": "mandalina",
        "nektarin": "seftali",
        "kuru-kayisi": "kayisi",
        "kuru-incir": "incir",
        "can-erigi": "erik",
        "frambuaz": "ahududu",
        "lime": "misket-limonu",
        "kornison": "tursu",
        "salatalik-tursusu": "tursu",
        "taze-nane": "nane",
        "taze-feslegen": "feslegen",
        "kultur-mantari": "mantar",
    ]

    /// Fruit and vegetables offered as one-tap picks when adding to the pantry, in display order.
    static let produceNames: [String] = [
        "domates", "salatalık", "biber", "sivri biber", "kapya biber", "çarliston biber", "soğan",
        "mor soğan", "taze soğan", "sarımsak", "patates", "tatlı patates", "havuç", "patlıcan", "kabak",
        "bal kabağı", "ıspanak", "pazı", "marul", "roka", "tere", "semizotu", "maydanoz", "dereotu",
        "nane", "fesleğen", "biberiye", "kekik", "brokoli", "karnabahar", "lahana", "kırmızı lahana",
        "brüksel lahanası", "pırasa", "kereviz", "turp", "pancar", "enginar", "bamya", "taze fasulye",
        "bezelye", "bakla", "kuşkonmaz", "mısır", "mantar", "zencefil", "limon", "misket limonu",
        "portakal", "mandalina", "greyfurt", "elma", "armut", "ayva", "muz", "çilek", "kiraz", "vişne",
        "kayısı", "şeftali", "erik", "incir", "üzüm", "karpuz", "kavun", "nar", "kivi", "ananas",
        "mango", "avokado", "hurma", "trabzon hurması", "dut", "yaban mersini", "ahududu", "böğürtlen",
        "kestane",
    ]

    /// `produceNames` that actually have bundled artwork.
    static var availableProduce: [String] {
        produceNames.filter { ingredient($0) != nil }
    }

    /// Pantry staples that never make a good picture of a whole dish.
    private static let staples: Set<String> = [
        "tuz", "karabiber", "pul-biber", "kimyon", "kekik", "nane", "su", "seker", "un", "sivi-yag",
        "zeytinyagi", "tereyagi", "domates-salcasi", "biber-salcasi", "sarimsak", "limon", "maydanoz",
    ]

    /// Bundled recipes use their own artwork. AI recipes borrow it when the title names a bundled
    /// dish, otherwise they show their most characteristic ingredient.
    static func recipe(_ recipe: Recipe) -> String? {
        if let own = existing("recipe-\(recipe.id)") { return own }
        if let byTitle = existing("recipe-\(slug(recipe.title))") { return byTitle }
        guard recipe.isAiGenerated else { return nil }
        let main = recipe.ingredients.filter { !$0.isOptional }
        for item in main where !staples.contains(slug(item.name)) {
            if let art = ingredient(item.name) { return art }
        }
        return nil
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

/// One-tap grid of illustrated fruit and vegetables; hands back a display name ("Kırmızı lahana").
struct ProducePicker: View {
    let onPick: (String) -> Void
    private var names: [String] { Illustration.availableProduce }
    private let columns = [GridItem(.adaptive(minimum: 68), spacing: 10)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(names, id: \.self) { name in
                let display = TextNormalizer.capitalizedTurkish(name)
                Button { onPick(display) } label: {
                    VStack(spacing: 4) {
                        IngredientThumbnail(normalizedName: name, category: .sebzeMeyve, size: 52)
                        Text(display)
                            .font(.caption2)
                            .foregroundStyle(Color.ink)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                            .frame(height: 28, alignment: .top)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(display)
                .accessibilityIdentifier("produce_\(Illustration.slug(name))")
            }
        }
        .padding(.vertical, 6)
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
