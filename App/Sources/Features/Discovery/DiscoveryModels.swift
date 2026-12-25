import NeYesemCore
import SwiftUI

// MARK: - Filters

/// Everything the "Filtrele" sheet can constrain. Wraps `RecipeSearchFilter` (catalog metadata)
/// and adds the app-only switches that depend on the user's preferences.
struct DiscoveryFilters: Equatable {
    var maxMinutes: Int?
    var categories: Set<RecipeCategory> = []
    var difficulties: Set<Difficulty> = []
    var occasions: Set<RecipeOccasion> = []
    var regions: Set<CuisineRegion> = []
    var dietaryTags: Set<DietaryTag> = []
    var onlyCookable = false
    var excludeDisliked = false
    var onlyFavorites = false

    static let empty = DiscoveryFilters()

    /// Time limits offered in the sheet ("Fark etmez" is `nil`).
    static let timeOptions: [Int] = [15, 30, 45, 60]

    var search: RecipeSearchFilter {
        RecipeSearchFilter(
            maxMinutes: maxMinutes,
            categories: categories,
            dietaryTags: dietaryTags,
            occasions: occasions,
            regions: regions,
            difficulties: difficulties,
            onlyCookable: onlyCookable
        )
    }

    /// Number of active constraints, for the badge on the filter button.
    var activeCount: Int {
        search.activeCount + (excludeDisliked ? 1 : 0) + (onlyFavorites ? 1 : 0)
    }

    var isEmpty: Bool { activeCount == 0 }

    /// A copy of `set` with `element` added, or removed when it was already there.
    static func toggling<Element: Hashable>(_ set: Set<Element>, _ element: Element) -> Set<Element> {
        set.contains(element) ? set.subtracting([element]) : set.union([element])
    }
}

// MARK: - Home hero

/// Part of the day, used to pick a fitting hero recipe on Home.
enum MealSlot {
    case breakfast, lunch, dinner, lateNight

    init(hour: Int) {
        switch hour {
        case 5..<11: self = .breakfast
        case 11..<16: self = .lunch
        case 16..<22: self = .dinner
        default: self = .lateNight
        }
    }

    /// Best fitting categories for this part of the day.
    var primary: Set<RecipeCategory> {
        switch self {
        case .breakfast: return [.kahvalti]
        case .lunch, .dinner: return [.anaYemek, .corba]
        case .lateNight: return [.atistirmalik, .salata]
        }
    }

    /// Acceptable when nothing primary is available.
    var secondary: Set<RecipeCategory> {
        switch self {
        case .breakfast: return [.corba, .salata]
        case .lunch, .dinner: return [.makarna, .salata]
        case .lateNight: return [.corba, .kahvalti]
        }
    }

    var readyHeadline: String {
        switch self {
        case .breakfast: return String(appLocalized: "Kahvaltıya hazır")
        case .lunch: return String(appLocalized: "Öğle yemeğine hazır")
        case .dinner: return String(appLocalized: "Akşam yemeğine hazır")
        case .lateNight: return String(appLocalized: "Gece için hafif bir şey")
        }
    }
}

/// Chooses the Home hero recipe: suits the time of day and is never a drink or a dessert.
enum HeroRecipePicker {
    static let excludedCategories: Set<RecipeCategory> = [.tatli, .icecek]

    /// `cookable` and `oneAway` are expected best-first. Cookable recipes win within each tier.
    static func pick(cookable: [RecipeMatch], oneAway: [RecipeMatch], hour: Int) -> RecipeMatch? {
        let slot = MealSlot(hour: hour)
        let allowed = Set(RecipeCategory.allCases).subtracting(excludedCategories)
        for categories in [slot.primary, slot.secondary, allowed] {
            for pool in [cookable, oneAway] {
                if let match = pool.first(where: { categories.contains($0.recipe.category) }) {
                    return match
                }
            }
        }
        return nil
    }
}

// MARK: - Formatting

/// Numbers with a Turkish decimal comma ("0,75", "1,5", "2").
enum TurkishNumber {
    static func format(_ value: Double, maxFractionDigits: Int = 2) -> String {
        guard value.isFinite else { return "0" }
        let factor = pow(10, Double(max(0, maxFractionDigits)))
        let rounded = (value * factor).rounded() / factor
        if rounded.rounded() == rounded, abs(rounded) < 1e9 {
            return String(Int(rounded))
        }
        return String(rounded).replacingOccurrences(of: ".", with: ",")
    }

    /// Grams of a macro: one decimal below 10 g, whole grams above.
    static func grams(_ value: Double) -> String {
        "\(format(value, maxFractionDigits: value < 10 ? 1 : 0)) g"
    }
}

/// Ingredient amount split into the household measure and its metric equivalent:
/// "1,5 su bardağı" + "300 ml". Unknown amounts stay unknown.
struct IngredientAmountText: Equatable {
    let primary: String
    let secondary: String?

    init?(_ ingredient: RecipeIngredient) {
        guard let quantity = ingredient.quantity,
              let amount = LocalizedQuantity.format(quantity, ingredient.unit) else { return nil }
        let english = ContentLocale.current == .en
        primary = english ? amount.replacingOccurrences(of: ",", with: ".") : amount

        // Core calculates the metric equivalent using the canonical ingredient name.
        // Only the value in parentheses is language-independent.
        guard let unit = ingredient.unit, let measure = KitchenMeasure(unit: unit) else {
            secondary = nil
            return
        }
        let text = KitchenUnits.formatted(quantity, measure, ingredient: ingredient.name)
        guard text.hasSuffix(")"), let open = text.range(of: " (", options: .backwards) else {
            secondary = nil
            return
        }
        let metric = String(text[open.upperBound...].dropLast())
        secondary = english ? metric.replacingOccurrences(of: ",", with: ".") : metric
    }

    var accessibilityText: String {
        guard let secondary else { return primary }
        let main: String = primary
        let metric: String = secondary.replacingOccurrences(of: "≈ ", with: "")
        return String(appLocalized: "\(main), yaklaşık \(metric)")
    }
}

// MARK: - Substitutions

/// A missing ingredient whose substitutions are shown in a sheet.
struct SubstitutionTarget: Identifiable {
    let ingredient: RecipeIngredient
    let substitutions: [IngredientSubstitution]
    let pantry: Set<String>

    var id: String { ingredient.name }
}

extension IngredientSubstitution {
    /// "1 yemek kaşığı tereyağı yerine 0,8 yemek kaşığı sıvı yağ", or the bare ratio when the
    /// recipe gives no amount.
    func usageText(for ingredient: RecipeIngredient) -> String {
        if let quantity = ingredient.quantity,
           let original: String = LocalizedQuantity.format(quantity, ingredient.unit),
           let replacement: String = LocalizedQuantity.format(substituteQuantity(for: quantity), ingredient.unit) {
            let ingredientName: String = ingredient.name
            return String(appLocalized: "\(original) \(ingredientName) yerine \(replacement) \(substitute)")
        }
        if ratio == 1 { return String(appLocalized: "Birebir kullanabilirsin") }
        return String(appLocalized: "1 ölçü yerine \(TurkishNumber.format(ratio)) ölçü")
    }
}

// MARK: - Region styling

extension CuisineRegion {
    /// Colour for region chips and tiles.
    var discoveryTint: Color {
        switch self {
        case .karadeniz: return .cobalt
        case .ege: return .olive
        case .akdeniz: return .mustard
        case .icAnadolu: return .mustard
        case .doguAnadolu: return .cobalt
        case .guneydogu: return .accent
        case .marmara: return .cobalt
        case .genel: return .inkSoft
        }
    }

    /// Regions shown in the "Yöresel" carousel ("Türkiye Geneli" is not a region of its own).
    static let regional: [CuisineRegion] = allCases.filter { $0 != .genel }
}
