import Foundation
import Testing
@testable import NeYesemCore

// Tricky allergen names: free-from markers, exemptions, prefix vs exact keywords, brands,
// punctuation, and the lenient/strict recipe rules with alternatives and optional items.

@Suite("AllergyGuard – tricky names")
struct AllergyGuardTrickyNameTests {
    private func found(_ name: String) -> Set<Allergen> {
        AllergyGuard.allergens(inIngredientNamed: name)
    }

    @Test("Free-from markers win over the keyword")
    func freeFrom() {
        #expect(found("glutensiz makarna").isEmpty)
        #expect(found("sütsüz çikolata").isEmpty)
    }

    @Test("Gluten-free flours are exempt, wheat flours are not")
    func flours() {
        #expect(found("pirinç unu").isEmpty)
        #expect(found("tam buğday unu").contains(.gluten))
        #expect(found("unlu mamul").contains(.gluten))
    }

    @Test("Exact keywords do not over-match as prefixes")
    func exactKeywords() {
        #expect(found("kekik").isEmpty)
        #expect(found("biraz tuz").isEmpty)
    }

    @Test("Pistachio is a tree nut, bare fıstık may also be peanut")
    func nuts() {
        #expect(found("Antep fıstığı") == [.kuruyemis])
        #expect(found("fıstık") == [.kuruyemis, .yerfistigi])
        #expect(found("yer fıstığı ezmesi") == [.kuruyemis, .yerfistigi])
    }

    @Test("Plant milks are not dairy")
    func plantMilk() {
        #expect(found("badem sütü") == [.kuruyemis])
    }

    @Test("A brand that looks like crayfish is not shellfish")
    func brandExemption() {
        #expect(found("Kerevitaş bezelye").isEmpty)
    }

    @Test("Sulphites: vinegar, dried apricots, E-numbers; sun-dried apricots are fine")
    func sulphites() {
        #expect(found("elma sirkesi").contains(.sulfit))
        #expect(found("kuru kayısı").contains(.sulfit))
        #expect(found("E220").contains(.sulfit))
        #expect(found("gün kurusu kayısı").isEmpty)
    }

    @Test("Compound foods carry every allergen")
    func compounds() {
        #expect(found("mayonez") == [.yumurta, .hardal])
        #expect(found("Simit") == [.gluten, .susam])
        #expect(found("tavuk bulyon").contains(.kereviz))
    }

    @Test("Case, suffixes and punctuation are tolerated")
    func formatting() {
        #expect(found("TEREYAĞI (tuzsuz)").contains(.sut))
        #expect(found("sütlü").contains(.sut))
    }
}

@Suite("AllergyGuard – recipe rules")
struct AllergyGuardRecipeRuleTests {
    private func recipe(_ ingredients: [RecipeIngredient]) -> Recipe {
        Recipe(
            id: "alerji",
            title: "Alerji testi",
            summary: "",
            category: .anaYemek,
            cookingTimeMinutes: 15,
            difficulty: .easy,
            servings: 2,
            ingredients: ingredients,
            steps: [RecipeStep(instruction: "Karıştır.")]
        )
    }

    @Test("No allergies means everything is safe and nothing needs swapping")
    func noAllergies() {
        let dish = recipe([RecipeIngredient(name: "süt")])
        #expect(AllergyGuard.isSafe(dish, for: Set<Allergen>()))
        #expect(AllergyGuard.substitutions(in: dish, avoiding: []).isEmpty)
    }

    @Test("A safe alternative keeps the recipe visible and is suggested")
    func alternative() {
        let dish = recipe([RecipeIngredient(name: "tereyağı", alternatives: ["zeytinyağı"]),
                           RecipeIngredient(name: "domates")])
        #expect(AllergyGuard.isSafe(dish, for: [.sut]))
        #expect(AllergyGuard.substitutions(in: dish, avoiding: [.sut]) ==
                [AllergenSubstitution(ingredient: "tereyağı", alternative: "zeytinyağı", allergens: [.sut])])
        // Strict rule still reports the allergen for the warning banner.
        #expect(AllergyGuard.allergens(in: dish).contains(.sut))
    }

    @Test("Optional allergens can be skipped")
    func optionalItem() {
        let dish = recipe([RecipeIngredient(name: "domates"), RecipeIngredient(name: "ceviz", isOptional: true)])
        #expect(AllergyGuard.isSafe(dish, for: [.kuruyemis]))
        #expect(AllergyGuard.substitutions(in: dish, avoiding: [.kuruyemis]) ==
                [AllergenSubstitution(ingredient: "ceviz", alternative: nil, allergens: [.kuruyemis])])
        #expect(AllergyGuard.allergens(in: dish) == [.kuruyemis])
    }

    @Test("A required allergen without a safe alternative is unsafe")
    func unsafe() {
        let dish = recipe([RecipeIngredient(name: "süt", alternatives: ["kefir"])])
        #expect(!AllergyGuard.isSafe(dish, for: [.sut]))
        #expect(!AllergyGuard.isSafe(dish, for: UserPreferences(allergies: [.sut])))
        #expect(AllergyGuard.substitutions(in: dish, avoiding: [.sut]).isEmpty)
    }

    @Test("Disliked names match canonical whole words")
    func disliked() {
        let dish = recipe([RecipeIngredient(name: "kuru soğan"), RecipeIngredient(name: "sivri biber")])
        #expect(AllergyGuard.containsDisliked(dish, disliked: ["Soğan"]))
        #expect(AllergyGuard.containsDisliked(dish, disliked: ["biber"]))
        #expect(!AllergyGuard.containsDisliked(dish, disliked: ["  "]))
        #expect(!AllergyGuard.containsDisliked(dish, disliked: ["sarımsak"]))
    }
}
