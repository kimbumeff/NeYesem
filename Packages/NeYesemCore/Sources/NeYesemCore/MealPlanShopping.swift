import Foundation

// "Eksikleri alışveriş listesine ekle" for a whole meal plan: missing ingredients of every
// planned recipe, scaled to the plan's servings and merged per ingredient with `KitchenUnits`.

/// One amount of an ingredient ("500 g", "2 yemek kaşığı").
public struct MealPlanAmount: Hashable, Sendable {
    public let quantity: Double
    public let unit: MeasureUnit?

    public init(quantity: Double, unit: MeasureUnit?) {
        self.quantity = quantity
        self.unit = unit
    }

    /// "500 g", "2 yemek kaşığı", "3" (no unit).
    public var text: String {
        QuantityFormatter.format(quantity, unit) ?? QuantityFormatter.formatNumber(quantity)
    }
}

/// A missing ingredient across the plan.
public struct MealPlanShoppingItem: Hashable, Sendable, Identifiable {
    /// Canonical, normalized ingredient name.
    public let name: String
    public let displayName: String
    /// Merged amounts; several entries only when units cannot be converted into each other.
    /// Empty when no recipe gave an amount.
    public let amounts: [MealPlanAmount]
    /// Recipes of the plan that need it, in plan order, without duplicates.
    public let recipeIds: [String]

    public init(name: String, displayName: String, amounts: [MealPlanAmount], recipeIds: [String]) {
        self.name = name
        self.displayName = displayName
        self.amounts = amounts
        self.recipeIds = recipeIds
    }

    public var id: String { name }

    /// "500 g + 2 adet", or nil when no amount is known.
    public var amountText: String? {
        amounts.isEmpty ? nil : amounts.map(\.text).joined(separator: " + ")
    }

    /// Units `QuantityParser` reads back exactly, with the word it understands.
    static let parserUnitWords: [MeasureUnit: String] = [
        .gram: "g", .kilogram: "kg", .mililitre: "ml", .litre: "l",
        .adet: "adet", .paket: "paket", .demet: "demet"
    ]

    /// Free text for `KitchenStore.addShopping(text:)`: "1,5 kg un" when the amount survives
    /// `QuantityParser`, otherwise only the name (never a wrong amount).
    public var shoppingText: String {
        guard amounts.count == 1, let amount = amounts.first, let unit = amount.unit,
              let word = Self.parserUnitWords[unit] else {
            return name
        }
        return "\(QuantityFormatter.formatNumber(amount.quantity)) \(word) \(name)"
    }
}

extension MealPlan {
    /// Missing ingredients of all planned recipes for `options.servings` people, merged per
    /// ingredient. Pantry presence follows `RecipeMatcher` (water and salt are never missing,
    /// optional ingredients never count). When an ingredient conflicts with `allergies` and the
    /// recipe lists a safe alternative, the alternative is what goes on the list.
    public func shoppingList(
        recipes: [Recipe],
        pantry: [InventoryItem],
        allergies: Set<Allergen> = [],
        matcher: RecipeMatcher = RecipeMatcher()
    ) -> [MealPlanShoppingItem] {
        let byId = Dictionary(recipes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var order: [String] = []
        var amounts: [String: [MealPlanAmount]] = [:]
        var sources: [String: [String]] = [:]
        for recipeId in recipeIds {
            guard let recipe = byId[recipeId] else { continue }
            for need in Self.missingNeeds(of: recipe, servings: options.servings, pantry: pantry,
                                          allergies: allergies, matcher: matcher) {
                if amounts[need.name] == nil {
                    order.append(need.name)
                    amounts[need.name] = []
                }
                if let amount = need.amount { amounts[need.name, default: []].append(amount) }
                if !(sources[need.name] ?? []).contains(recipeId) { sources[need.name, default: []].append(recipeId) }
            }
        }
        return order.map { name in
            MealPlanShoppingItem(
                name: name,
                displayName: TextNormalizer.capitalizedTurkish(name),
                amounts: MealPlanAmountMerger.merge(amounts[name] ?? [], ingredient: name),
                recipeIds: sources[name] ?? []
            )
        }
    }

    struct Need {
        let name: String
        let amount: MealPlanAmount?
    }

    static func missingNeeds(
        of recipe: Recipe,
        servings: Int,
        pantry: [InventoryItem],
        allergies: Set<Allergen>,
        matcher: RecipeMatcher
    ) -> [Need] {
        let match = matcher.match(recipe, inventory: pantry)
        let missingNames = Set(match.missing.map(\.name))
        return ServingScaler.scaledIngredients(recipe, to: servings)
            .filter { !$0.isOptional && missingNames.contains($0.name) }
            .compactMap { ingredient -> Need? in
                let name = TextNormalizer.normalizeIngredient(safeName(of: ingredient, avoiding: allergies))
                guard !name.isEmpty else { return nil }
                let amount = ingredient.quantity.flatMap { quantity -> MealPlanAmount? in
                    guard quantity.isFinite, quantity > 0 else { return nil }
                    return MealPlanAmount(quantity: quantity, unit: ingredient.unit)
                }
                return Need(name: name, amount: amount)
            }
    }

    /// The ingredient's own name, or its first allergy-safe alternative when the name conflicts.
    static func safeName(of ingredient: RecipeIngredient, avoiding allergies: Set<Allergen>) -> String {
        guard !allergies.isEmpty,
              !AllergyGuard.allergens(inIngredientNamed: ingredient.name).isDisjoint(with: allergies) else {
            return ingredient.name
        }
        let safe = ingredient.alternatives.first {
            AllergyGuard.allergens(inIngredientNamed: $0).isDisjoint(with: allergies)
        }
        return safe ?? ingredient.name
    }
}

/// Merges amounts of one ingredient. Same units are summed; mixed volume/weight units are brought
/// to millilitres or grams (via the ingredient's density when both appear); countable units that
/// cannot be converted stay separate. Countable units are rounded up (nobody buys half an egg).
enum MealPlanAmountMerger {
    static let roundedUpUnits: Set<MeasureUnit> = [.adet, .paket, .demet, .dis, .tutam]

    static func merge(_ amounts: [MealPlanAmount], ingredient: String) -> [MealPlanAmount] {
        let summed = sumByUnit(amounts)
        let merged = summed.count <= 1 ? summed : sumByUnit(summed.map { toBase($0, ingredient: ingredient, preferGrams: hasWeight(summed)) })
        return merged.map { finished($0, ingredient: ingredient) }
    }

    /// Sums amounts sharing a unit, keeping first-appearance order.
    static func sumByUnit(_ amounts: [MealPlanAmount]) -> [MealPlanAmount] {
        var order: [MeasureUnit?] = []
        var totals: [MeasureUnit?: Double] = [:]
        for amount in amounts {
            // A bare count ("3 domates") is the same as "3 adet".
            let unit = amount.unit ?? .adet
            if totals[unit] == nil { order.append(unit) }
            totals[unit, default: 0] += amount.quantity
        }
        return order.map { MealPlanAmount(quantity: totals[$0] ?? 0, unit: $0) }
    }

    static func hasWeight(_ amounts: [MealPlanAmount]) -> Bool {
        amounts.contains { $0.unit.flatMap(KitchenUnits.grams(per:)) != nil }
    }

    /// Volume → ml (or g when weights are present and the density is known), weight → g.
    static func toBase(_ amount: MealPlanAmount, ingredient: String, preferGrams: Bool) -> MealPlanAmount {
        guard let unit = amount.unit else { return amount }
        if KitchenUnits.grams(per: unit) != nil,
           let grams = KitchenUnits.convert(amount.quantity, from: unit, to: .gram) {
            return MealPlanAmount(quantity: grams, unit: .gram)
        }
        guard KitchenUnits.millilitres(per: unit) != nil else { return amount }
        if preferGrams, let grams = KitchenUnits.convert(amount.quantity, from: unit, to: .gram, ingredient: ingredient) {
            return MealPlanAmount(quantity: grams, unit: .gram)
        }
        let millilitres = KitchenUnits.convert(amount.quantity, from: unit, to: .mililitre) ?? amount.quantity
        return MealPlanAmount(quantity: millilitres, unit: .mililitre)
    }

    /// Kitchen-friendly rounding, then 1000 g → 1 kg and 1000 ml → 1 L.
    static func finished(_ amount: MealPlanAmount, ingredient: String) -> MealPlanAmount {
        let unit = amount.unit ?? .adet
        let quantity = roundedUpUnits.contains(unit)
            ? (amount.quantity - 0.000_001).rounded(.up)
            : ServingScaler.rounded(amount.quantity, unit: unit, ingredient: ingredient)
        let positive = max(quantity, ServingScaler.roundingStep(for: quantity, unit: unit, ingredient: ingredient))
        switch amount.unit {
        case .gram? where positive >= 1000:
            return MealPlanAmount(quantity: ServingScaler.cleaned(positive / 1000), unit: .kilogram)
        case .mililitre? where positive >= 1000:
            return MealPlanAmount(quantity: ServingScaler.cleaned(positive / 1000), unit: .litre)
        default:
            return MealPlanAmount(quantity: positive, unit: amount.unit)
        }
    }
}
