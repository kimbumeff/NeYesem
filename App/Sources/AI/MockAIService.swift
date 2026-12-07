import Foundation
import NeYesemCore

/// Deterministic AI for UI tests (`-uiTesting`) and previews. Output is fixed by
/// docs/ARCHITECTURE.md — UI tests assert on it, so do not change it casually.
@MainActor
final class MockAIService: AIService {
    static let responseDelayNanoseconds: UInt64 = 600_000_000
    static let recipeId = "ai-mock-firinda-sebzeli-omlet"

    var isAvailable: Bool { true }

    func scan(images: [Data]) async throws -> [ScannedItem] {
        try await Task.sleep(nanoseconds: Self.responseDelayNanoseconds)
        return [
            ScannedItem(
                normalizedName: "süt", displayName: "Süt", quantity: 1, unit: .litre,
                brand: nil, category: .sutUrunleri, confidence: 0.95
            ),
            ScannedItem(
                normalizedName: "yumurta", displayName: "Yumurta", quantity: 10, unit: .adet,
                brand: nil, category: .kahvaltilik, confidence: 0.9
            ),
            ScannedItem(
                normalizedName: "domates", displayName: "Domates", quantity: nil, unit: nil,
                brand: nil, category: .sebzeMeyve, confidence: 0.55
            )
        ]
    }

    func chefRecipe(for request: ChefRequest) async throws -> Recipe {
        try await Task.sleep(nanoseconds: Self.responseDelayNanoseconds)
        return Recipe(
            id: Self.recipeId,
            title: "Fırında Sebzeli Omlet",
            summary: "Dolabındaki yumurta ve domatesle fırında kabaran, hafif bir kahvaltı.",
            category: .kahvalti,
            cookingTimeMinutes: 25,
            difficulty: .easy,
            servings: 2,
            dietaryTags: [.vejetaryen],
            ingredients: [
                RecipeIngredient(name: "yumurta", quantity: 4, unit: .adet),
                RecipeIngredient(name: "domates", quantity: 1, unit: .adet),
                RecipeIngredient(name: "sivri biber", quantity: 2, unit: .adet),
                RecipeIngredient(name: "tuz", quantity: 1, unit: .tutam)
            ],
            steps: [
                RecipeStep(instruction: "Fırını 180 dereceye ısıt. Domatesi ve biberleri küçük doğra."),
                RecipeStep(instruction: "Yumurtaları tuzla çırp, sebzeleri ekleyip yağlanmış küçük bir fırın kabına dök."),
                RecipeStep(
                    instruction: "Ortası tamamen pişip sertleşene kadar yaklaşık 20 dakika fırında pişir.",
                    timerSeconds: 1200
                )
            ],
            isAiGenerated: true
        )
    }
}

/// Used when Firebase is not configured in this build: AI is shown as unavailable.
@MainActor
final class UnavailableAIService: AIService {
    var isAvailable: Bool { false }

    func scan(images: [Data]) async throws -> [ScannedItem] {
        throw AIServiceError.notConfigured
    }

    func chefRecipe(for request: ChefRequest) async throws -> Recipe {
        throw AIServiceError.notConfigured
    }
}
