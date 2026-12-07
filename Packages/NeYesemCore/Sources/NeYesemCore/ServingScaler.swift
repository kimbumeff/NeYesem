import Foundation

/// Scales a recipe's ingredient amounts to another number of servings with kitchen-friendly
/// rounding. Unknown (`nil`) quantities stay unknown; per-serving nutrition is unchanged.
public enum ServingScaler {
    /// Multiplier from `original` to `target` servings; 1 when either is not positive.
    public static func factor(from original: Int, to target: Int) -> Double {
        guard original > 0, target > 0 else { return 1 }
        return Double(target) / Double(original)
    }

    /// The recipe for `servings` people. Returns the recipe unchanged when `servings` is not
    /// positive or equals the recipe's own servings.
    public static func scaled(_ recipe: Recipe, to servings: Int) -> Recipe {
        guard servings > 0, recipe.servings > 0, servings != recipe.servings else { return recipe }
        return Recipe(
            id: recipe.id,
            title: recipe.title,
            summary: recipe.summary,
            category: recipe.category,
            cookingTimeMinutes: recipe.cookingTimeMinutes,
            difficulty: recipe.difficulty,
            servings: servings,
            dietaryTags: recipe.dietaryTags,
            ingredients: scaledIngredients(recipe, to: servings),
            steps: recipe.steps,
            isAiGenerated: recipe.isAiGenerated,
            nutrition: recipe.nutrition,
            occasions: recipe.occasions,
            region: recipe.region
        )
    }

    /// The recipe's ingredients with quantities scaled and rounded for `servings` people.
    public static func scaledIngredients(_ recipe: Recipe, to servings: Int) -> [RecipeIngredient] {
        let multiplier = factor(from: recipe.servings, to: servings)
        guard multiplier != 1 else { return recipe.ingredients }
        return recipe.ingredients.map { ingredient in
            RecipeIngredient(
                name: ingredient.name,
                quantity: ingredient.quantity.map {
                    rounded($0 * multiplier, unit: ingredient.unit, ingredient: ingredient.name)
                },
                unit: ingredient.unit,
                note: ingredient.note,
                isOptional: ingredient.isOptional,
                alternatives: ingredient.alternatives
            )
        }
    }

    /// Rounds a scaled amount to a step that makes sense for its unit; a positive amount never
    /// rounds to zero (the smallest step is kept instead).
    public static func rounded(_ quantity: Double, unit: MeasureUnit?, ingredient: String) -> Double {
        guard quantity.isFinite, quantity > 0 else { return max(0, quantity.isFinite ? quantity : 0) }
        let step = roundingStep(for: quantity, unit: unit, ingredient: ingredient)
        let value = (quantity / step).rounded() * step
        return cleaned(max(step, value))
    }

    /// Rounding step for an amount in `unit`.
    static func roundingStep(for quantity: Double, unit: MeasureUnit?, ingredient: String) -> Double {
        switch unit ?? .adet {
        case .adet:
            return isWholeOnly(ingredient) ? 1 : 0.5
        case .gram:
            if quantity < 10 { return 1 }
            if quantity < 50 { return 5 }
            if quantity < 250 { return 10 }
            return 25
        case .mililitre:
            return quantity < 100 ? 5 : 10
        case .kilogram, .litre:
            return 0.05
        case .suBardagi, .cayBardagi:
            return 0.25
        case .yemekKasigi, .tatliKasigi, .cayKasigi, .paket, .demet:
            return 0.5
        case .tutam, .dis:
            return 1
        }
    }

    /// Items that cannot be split in a home kitchen (eggs).
    static func isWholeOnly(_ ingredient: String) -> Bool {
        let name = TextNormalizer.normalizeIngredient(ingredient)
        return name == "yumurta" || IngredientMatcher.isVariety(name, of: "yumurta")
    }

    static func cleaned(_ value: Double) -> Double {
        (value * 1_000_000).rounded() / 1_000_000
    }
}
