import Foundation
import Testing
@testable import NeYesemCore

// The 14 major allergens (Türk Gıda Kodeksi / EU 1169/2011): keyword coverage, exemptions,
// backward compatibility of the older categories and tolerant decoding of stored preferences.

private let newAllergenPositiveCases: [(String, Allergen)] = [
    ("yer fıstığı", .yerfistigi),
    ("kavrulmuş yer fıstığı", .yerfistigi),
    ("yerfıstığı", .yerfistigi),
    ("yer fıstıklı kurabiye", .yerfistigi),
    ("fıstık ezmesi", .yerfistigi),
    ("fıstık yağı", .yerfistigi),
    ("fıstık", .yerfistigi),
    ("kereviz", .kereviz),
    ("kereviz sapı", .kereviz),
    ("kereviz kökü", .kereviz),
    ("kerevizli salata", .kereviz),
    ("tavuk bulyon", .kereviz),
    ("hardal", .hardal),
    ("hardal tohumu", .hardal),
    ("dijon hardalı", .hardal),
    ("bal hardal sos", .hardal),
    ("mayonez", .hardal),
    ("üzüm sirkesi", .sulfit),
    ("elma sirkesi", .sulfit),
    ("kırmızı şarap", .sulfit),
    ("şarabı", .sulfit),
    ("kuru kayısı", .sulfit),
    ("balzamik sirke", .sulfit),
    ("limon sosu", .sulfit),
    ("sülfürlü kayısı", .sulfit),
    ("acı bakla", .acibakla),
    ("acı baklası", .acibakla),
    ("lupin unu", .acibakla),
    ("termiye", .acibakla),
    ("midye", .yumusakca),
    ("midye dolma", .yumusakca),
    ("kalamar tava", .yumusakca),
    ("ahtapot", .yumusakca),
    ("istiridye", .yumusakca),
    ("salyangoz", .yumusakca),
    ("mürekkep balığı", .yumusakca),
    ("deniz tarağı", .yumusakca)
]

private let newAllergenNegativeCases: [(String, Allergen)] = [
    ("antep fıstığı", .yerfistigi),
    ("antep fıstıklı baklava", .yerfistigi),
    ("antep fıstık ezmesi", .yerfistigi),
    ("çam fıstığı", .yerfistigi),
    ("fındık", .yerfistigi),
    ("kerevit", .kereviz),
    ("maydanoz", .kereviz),
    ("kerevizsiz çorba", .kereviz),
    ("hardalsız mayonez", .hardal),
    ("harnup", .hardal),
    ("gün kurusu kayısı", .sulfit),
    ("sülfitsiz kuru kayısı", .sulfit),
    ("kayısı", .sulfit),
    ("üzüm", .sulfit),
    ("bakla", .acibakla),
    ("baklava", .acibakla),
    ("karides", .yumusakca),
    ("yengeç", .yumusakca),
    ("somon", .yumusakca)
]

@Suite("AllergyGuard: 14 major allergens")
struct AllergenCoverageTests {
    @Test("Every allergen has at least one keyword")
    func everyAllergenHasKeywords() {
        // Act
        let uncovered = Allergen.allCases.filter { allergen in
            (AllergyGuard.keywords[allergen] ?? []).isEmpty && (AllergyGuard.exactKeywords[allergen] ?? []).isEmpty
        }

        // Assert
        #expect(uncovered.isEmpty, "No keywords for \(uncovered)")
    }

    @Test("New allergens are detected in Turkish ingredient names", arguments: newAllergenPositiveCases)
    func detectsNewAllergen(name: String, allergen: Allergen) {
        // Act
        let found = AllergyGuard.allergens(inIngredientNamed: name)

        // Assert
        #expect(found.contains(allergen), "'\(name)' should contain \(allergen)")
    }

    @Test("Exemptions and free-from markers prevent false positives", arguments: newAllergenNegativeCases)
    func noFalsePositive(name: String, allergen: Allergen) {
        // Act
        let found = AllergyGuard.allergens(inIngredientNamed: name)

        // Assert
        #expect(!found.contains(allergen), "'\(name)' should not contain \(allergen)")
    }

    @Test("Pistachio stays a tree nut and is not a peanut")
    func pistachioIsTreeNutOnly() {
        // Act
        let found = AllergyGuard.allergens(inIngredientNamed: "antep fıstığı")

        // Assert
        #expect(found == [.kuruyemis])
    }

    @Test("Peanut is flagged as peanut and, for existing users, still as tree nut")
    func peanutKeepsLegacyTreeNutWarning() {
        // Act
        let found = AllergyGuard.allergens(inIngredientNamed: "yer fıstığı")

        // Assert
        #expect(found == [.yerfistigi, .kuruyemis])
    }

    @Test("Molluscs are flagged as molluscs and, for existing users, still as shellfish")
    func molluscKeepsLegacyShellfishWarning() {
        // Act
        let found = AllergyGuard.allergens(inIngredientNamed: "midye")

        // Assert
        #expect(found == [.yumusakca, .kabuklu])
    }

    @Test("Crustaceans are not molluscs")
    func crustaceanIsNotMollusc() {
        // Act
        let found = AllergyGuard.allergens(inIngredientNamed: "karides")

        // Assert
        #expect(found == [.kabuklu])
    }

    @Test("Lupin flour is gluten-free but lupin")
    func lupinFlour() {
        // Act
        let found = AllergyGuard.allergens(inIngredientNamed: "lupin unu")

        // Assert
        #expect(found == [.acibakla])
    }

    @Test("Kerevitaş brand is not crayfish")
    func kerevitasBrand() {
        // Act
        let found = AllergyGuard.allergens(inIngredientNamed: "Kerevitaş bezelye")

        // Assert
        #expect(!found.contains(.kabuklu))
    }

    @Test("A recipe with mustard is hidden for a mustard allergy and shown otherwise")
    func recipeFiltering() {
        // Arrange
        let salad = Recipe(
            id: "hardalli-salata",
            title: "Hardallı Salata",
            summary: "",
            category: .anaYemek,
            cookingTimeMinutes: 10,
            difficulty: .easy,
            servings: 2,
            ingredients: [RecipeIngredient(name: "marul"), RecipeIngredient(name: "hardal")],
            steps: [RecipeStep(instruction: "Karıştır.")]
        )

        // Act & Assert
        #expect(!AllergyGuard.isSafe(salad, for: [.hardal]))
        #expect(AllergyGuard.isSafe(salad, for: [.kereviz, .sulfit]))
    }
}

@Suite("Allergen persistence")
struct AllergenPersistenceTests {
    @Test("Existing raw values never change", arguments: [(Allergen, String)]([
        (.gluten, "gluten"), (.sut, "sut"), (.yumurta, "yumurta"), (.kuruyemis, "kuruyemis"),
        (.balik, "balik"), (.kabuklu, "kabuklu"), (.soya, "soya"), (.susam, "susam"),
        (.yerfistigi, "yerfistigi"), (.kereviz, "kereviz"), (.hardal, "hardal"), (.sulfit, "sulfit"),
        (.acibakla, "acibakla"), (.yumusakca, "yumusakca")
    ]))
    func stableRawValues(allergen: Allergen, raw: String) {
        #expect(allergen.rawValue == raw)
    }

    @Test("There are 14 allergens with distinct display names")
    func fourteenAllergens() {
        #expect(Allergen.allCases.count == 14)
        #expect(Set(Allergen.allCases.map(\.displayName)).count == 14)
    }

    @Test("Unknown allergen from a newer app version does not drop the preferences")
    func unknownAllergenIsSkipped() throws {
        // Arrange
        let json = #"{"allergies":["gluten","hardal","gelecekteki_alerjen"],"dislikedIngredients":["bamya"],"defaultServings":3}"#

        // Act
        let prefs = try JSONDecoder().decode(UserPreferences.self, from: Data(json.utf8))

        // Assert
        #expect(prefs.allergies == [.gluten, .hardal])
        #expect(prefs.dislikedIngredients == ["bamya"])
        #expect(prefs.defaultServings == 3)
    }

    @Test("New allergens round-trip through Codable")
    func roundTrip() throws {
        // Arrange
        let prefs = UserPreferences(allergies: Set(Allergen.allCases))

        // Act
        let decoded = try JSONDecoder().decode(UserPreferences.self, from: JSONEncoder().encode(prefs))

        // Assert
        #expect(decoded.allergies == Set(Allergen.allCases))
    }
}
