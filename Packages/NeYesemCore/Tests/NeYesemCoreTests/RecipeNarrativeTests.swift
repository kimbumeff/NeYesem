import Testing
@testable import NeYesemCore

@Suite("Recipe text and ingredient conflicts")
struct RecipeNarrativeTests {
    private func dish(_ step: String, title: String = "Pilav", summary: String = "", note: String? = nil) -> Recipe {
        Recipe(id: "same", title: title, summary: summary, category: .anaYemek,
               cookingTimeMinutes: 10, difficulty: .easy, servings: 2,
               ingredients: [RecipeIngredient(name: "pirinç", note: note)],
               steps: [RecipeStep(instruction: step)])
    }

    @Test func checkAllGroupsInBothLanguages() {
        let pairs: [Allergen: (String, String)] = [
            .gluten: ("buğday", "wheat"), .sut: ("yoğurt", "milk"), .yumurta: ("yumurta", "eggs"),
            .kuruyemis: ("badem", "almonds"), .balik: ("somon", "fish"), .kabuklu: ("karides", "shrimp"),
            .soya: ("soya", "soy sauce"), .susam: ("tahinli", "sesame"), .yerfistigi: ("yer fıstığı", "peanuts"),
            .kereviz: ("kereviz", "celery"), .hardal: ("hardal", "mustard"), .sulfit: ("sirke", "sulfites"),
            .acibakla: ("acı bakla", "lupin"), .yumusakca: ("midye", "mussels")
        ]
        #expect(Set(pairs.keys) == Set(Allergen.allCases))
        for (group, pair) in pairs {
            for token in [pair.0, pair.1] {
                let recipe = dish("Son olarak \(token) ekle.")
                #expect(AllergyGuard.allergens(in: recipe).contains(group))
                #expect(!AllergyGuard.isSafe(recipe, for: Set([group])))
            }
        }
    }

    @Test func noteTitleSummaryAndStaleCache() {
        for recipe in [dish("", title: "Tahinli sos"), dish("", summary: "Top with sesame."),
                       dish("", note: "susamlı"), dish("Sütsüz taban yap. Süt ekle.")] {
            #expect(!AllergyGuard.isSafe(recipe, for: [.susam, .sut]))
        }
        #expect(AllergyGuard.isSafe(dish("Slice the eggplant. Patatesi soy."), for: [.yumurta, .soya, .susam, .sut]))
    }

    @Test func riceFlourExemptionIsLocal() {
        #expect(!AllergyGuard.allergens(inText: "Rice flour and milk. Pirinç unlu süt.").contains(.gluten))
        #expect(AllergyGuard.allergens(inText: "Rice flour, then add flour.").contains(.gluten))
        #expect(AllergyGuard.allergens(inText: "Pirinç unlu süte buğday unu ekle.").contains(.gluten))
    }

    @Test func noUndeclaredSesameInPastries() throws {
        let pastries = try RecipeCatalog.loadBundled().filter { ["mayali-pogaca", "tuzlu-kurabiye"].contains($0.id) }
        #expect(pastries.count == 2)
        for recipe in pastries { #expect(!AllergyGuard.allergens(in: recipe).contains(.susam)) }
    }
}
