import Foundation
import Testing
@testable import NeYesemCore

@Suite("AIResponseParser – vision")
struct AIScanParsingTests {
    @Test("'2L Pınar Süt' becomes süt, 2 L, brand Pınar")
    func brandedMilkFromStructuredFields() throws {
        let json = """
        {"items":[{"name":"2L Pınar Süt","normalizedName":"süt","quantity":2,"unit":"L","brand":"Pınar","confidence":0.92}]}
        """
        let items = try AIResponseParser.parseScan(json)
        #expect(items.count == 1)
        let milk = try #require(items.first)
        #expect(milk.normalizedName == "süt")
        #expect(milk.displayName == "Süt")
        #expect(milk.quantity == 2)
        #expect(milk.unit == .litre)
        #expect(milk.brand == "Pınar")
        #expect(milk.category == .sutUrunleri)
        #expect(milk.confidence == 0.92)
    }

    @Test("Quantity written only in the name is read, brand words are removed")
    func quantityFromNameOnly() throws {
        let json = #"{"items":[{"name":"2L Pınar Süt","normalizedName":null,"quantity":null,"unit":null,"brand":"Pınar","confidence":0.8}]}"#
        let milk = try #require(try AIResponseParser.parseScan(json).first)
        #expect(milk.normalizedName == "süt")
        #expect(milk.quantity == 2)
        #expect(milk.unit == .litre)
    }

    @Test("'Yoğurt' without a visible quantity stays nil")
    func yogurtWithoutQuantity() throws {
        let json = #"{"items":[{"name":"Yoğurt","normalizedName":"yoğurt","quantity":null,"unit":null,"brand":null,"confidence":0.7}]}"#
        let yogurt = try #require(try AIResponseParser.parseScan(json).first)
        #expect(yogurt.normalizedName == "yoğurt")
        #expect(yogurt.displayName == "Yoğurt")
        #expect(yogurt.quantity == nil)
        #expect(yogurt.unit == nil)
        #expect(yogurt.brand == nil)
    }

    @Test("Unit given but quantity missing keeps both nil")
    func unitWithoutQuantity() throws {
        let json = #"{"items":[{"name":"Peynir","quantity":null,"unit":"kg","confidence":0.6}]}"#
        let cheese = try #require(try AIResponseParser.parseScan(json).first)
        #expect(cheese.quantity == nil)
        #expect(cheese.unit == nil)
    }

    @Test("JSON wrapped in ```json fences and prose is accepted")
    func codeFences() throws {
        let text = """
        Here you go:
        ```json
        {"items":[{"name":"Domates","normalizedName":"domates","quantity":3,"unit":"adet","confidence":0.9}]}
        ```
        """
        let items = try AIResponseParser.parseScan(text)
        #expect(items.map(\.normalizedName) == ["domates"])
        #expect(items.first?.quantity == 3)
        #expect(items.first?.unit == .adet)
    }

    @Test("A bare top-level array is accepted")
    func bareArray() throws {
        let items = try AIResponseParser.parseScan(#"[{"name":"Elma","confidence":0.8}]"#)
        #expect(items.map(\.normalizedName) == ["elma"])
    }

    @Test("Junk answers throw typed errors", arguments: ["not json at all", "{\"items\": [", "```json\n```"])
    func junk(text: String) {
        #expect(throws: AIResponseParsingError.invalidJSON) {
            try AIResponseParser.parseScan(text)
        }
    }

    @Test("Empty answer throws emptyResponse")
    func emptyAnswer() {
        #expect(throws: AIResponseParsingError.emptyResponse) {
            try AIResponseParser.parseScan("   \n")
        }
    }

    @Test("Empty item list returns no items")
    func emptyItems() throws {
        #expect(try AIResponseParser.parseScan(#"{"items":[]}"#).isEmpty)
        #expect(try AIResponseParser.parseScan(#"{"items":null}"#).isEmpty)
    }

    @Test("Malformed elements are skipped, valid ones kept")
    func lossyElements() throws {
        let json = #"{"items":[{"name":42},"oops",{"name":"Havuç","quantity":"1,5","unit":"kilo","confidence":"0.9"}]}"#
        let items = try AIResponseParser.parseScan(json)
        #expect(items.count == 1)
        #expect(items.first?.normalizedName == "havuç")
        #expect(items.first?.quantity == 1.5)
        #expect(items.first?.unit == .kilogram)
        #expect(items.first?.confidence == 0.9)
    }

    @Test("Empty, null-like and letterless names are dropped")
    func emptyNames() throws {
        let json = #"{"items":[{"name":"","confidence":0.9},{"name":"null"},{"name":"   "},{"name":"12345"},{"name":"Su"}]}"#
        let items = try AIResponseParser.parseScan(json)
        #expect(items.map(\.normalizedName) == ["su"])
    }

    @Test("Unsafe quantities are dropped", arguments: [0.0, -2.0, 250_000.0])
    func unsafeQuantities(value: Double) throws {
        let json = #"{"items":[{"name":"Un","quantity":\#(value),"unit":"kg","confidence":0.8}]}"#
        let flour = try #require(try AIResponseParser.parseScan(json).first)
        #expect(flour.quantity == nil)
        #expect(flour.unit == nil)
    }

    @Test("Unknown unit text means no quantity")
    func unknownUnit() throws {
        let json = #"{"items":[{"name":"Zeytin","quantity":2,"unit":"kavanozcuk","confidence":0.8}]}"#
        let olives = try #require(try AIResponseParser.parseScan(json).first)
        #expect(olives.quantity == nil)
        #expect(olives.unit == nil)
    }

    @Test("Whole number without unit is a count; fraction without unit is dropped")
    func countsWithoutUnit() throws {
        let json = #"{"items":[{"name":"Yumurta","quantity":10,"unit":null,"confidence":0.9},{"name":"Peynir","quantity":0.5,"unit":null,"confidence":0.9}]}"#
        let items = try AIResponseParser.parseScan(json)
        #expect(items[0].quantity == 10)
        #expect(items[0].unit == .adet)
        #expect(items[1].quantity == nil)
    }

    @Test("Units map from Turkish, English and abbreviations", arguments: [(String, MeasureUnit)]([
        ("L", .litre), ("lt", .litre), ("ml", .mililitre), ("gr", .gram), ("grams", .gram),
        ("KG", .kilogram), ("tane", .adet), ("pcs", .adet), ("Paket", .paket), ("demet", .demet),
        ("Yemek Kaşığı", .yemekKasigi), ("tbsp", .yemekKasigi), ("yemek_kasigi", .yemekKasigi),
        ("tatlı kaşığı", .tatliKasigi), ("çay kaşığı", .cayKasigi), ("tsp", .cayKasigi),
        ("su bardağı", .suBardagi), ("cups", .suBardagi), ("çay bardağı", .cayBardagi),
        ("tutam", .tutam), ("diş", .dis), ("cloves", .dis)
    ]))
    func unitMapping(text: String, expected: MeasureUnit) {
        #expect(AIResponseParser.unit(from: text) == expected)
    }

    @Test("Unknown or empty unit text maps to nil", arguments: ["", "  ", "parsec", "kavanoz"])
    func unknownUnits(text: String) {
        #expect(AIResponseParser.unit(from: text) == nil)
    }

    @Test("Large metric amounts are canonicalized")
    func canonicalized() throws {
        let json = #"{"items":[{"name":"Ayran","quantity":1500,"unit":"ml","confidence":0.8}]}"#
        let ayran = try #require(try AIResponseParser.parseScan(json).first)
        #expect(ayran.quantity == 1.5)
        #expect(ayran.unit == .litre)
    }

    @Test("Valid model category wins; invalid or 'diger' falls back to the guesser")
    func categories() throws {
        let json = #"{"items":[{"name":"Sucuk","category":"kahvaltilik","confidence":0.8},{"name":"Domates","category":"vegetables","confidence":0.8},{"name":"Mercimek","category":"diger","confidence":0.8}]}"#
        let items = try AIResponseParser.parseScan(json)
        #expect(items[0].category == .kahvaltilik)
        #expect(items[1].category == .sebzeMeyve)
        #expect(items[2].category == .bakliyat)
    }

    @Test("Confidence is clamped and percentage values are scaled")
    func confidenceClamping() throws {
        let json = #"{"items":[{"name":"A elma","confidence":-1},{"name":"B armut","confidence":85},{"name":"C ayva","confidence":500},{"name":"D nar"}]}"#
        let items = try AIResponseParser.parseScan(json)
        #expect(items.map(\.confidence) == [0, 0.85, 1, 0.5])
    }

    @Test("Duplicates with the same unit are summed")
    func duplicatesSummed() throws {
        let json = #"{"items":[{"name":"Süt","quantity":1,"unit":"L","brand":"Pınar","confidence":0.6},{"name":"süt","quantity":1,"unit":"litre","brand":"Pınar","confidence":0.9}]}"#
        let items = try AIResponseParser.parseScan(json)
        #expect(items.count == 1)
        #expect(items[0].quantity == 2)
        #expect(items[0].unit == .litre)
        #expect(items[0].brand == "Pınar")
        #expect(items[0].confidence == 0.9)
    }

    @Test("Duplicates in compatible metric units are converted and summed")
    func duplicatesConverted() throws {
        let json = #"{"items":[{"name":"Süt","quantity":1,"unit":"L","confidence":0.8},{"name":"Süt","quantity":500,"unit":"ml","confidence":0.8}]}"#
        let items = try AIResponseParser.parseScan(json)
        #expect(items.count == 1)
        #expect(items[0].quantity == 1.5)
        #expect(items[0].unit == .litre)
    }

    @Test("Duplicate without quantity keeps the one with quantity")
    func duplicatesKeepKnown() throws {
        let json = #"{"items":[{"name":"Yoğurt","quantity":null,"confidence":0.5},{"name":"Yoğurt","quantity":500,"unit":"g","brand":"Sütaş","confidence":0.7}]}"#
        let items = try AIResponseParser.parseScan(json)
        #expect(items.count == 1)
        #expect(items[0].quantity == 500)
        #expect(items[0].unit == .gram)
        #expect(items[0].brand == "Sütaş")
    }

    @Test("Contradictory package units stay separate")
    func contradictoryUnitsStaySeparate() throws {
        let json = #"{"items":[{"name":"Makarna","quantity":2,"unit":"paket","confidence":0.8},{"name":"Makarna","quantity":500,"unit":"g","confidence":0.8}]}"#
        let items = try AIResponseParser.parseScan(json)
        #expect(items.count == 2)
    }

    @Test("Different brands merge but drop the brand")
    func differentBrands() throws {
        let json = #"{"items":[{"name":"Süt","quantity":1,"unit":"L","brand":"Pınar","confidence":0.8},{"name":"Süt","quantity":1,"unit":"L","brand":"Sütaş","confidence":0.8}]}"#
        let items = try AIResponseParser.parseScan(json)
        #expect(items.count == 1)
        #expect(items[0].quantity == 2)
        #expect(items[0].brand == nil)
    }

    @Test("Aliases are applied to names")
    func aliases() throws {
        let items = try AIResponseParser.parseScan(#"{"items":[{"name":"Ayçiçek Yağı","confidence":0.8}]}"#)
        #expect(items.first?.normalizedName == "sıvı yağ")
    }
}

@Suite("AIResponseParser – chef")
struct AIChefParsingTests {
    static let validRecipeJSON = """
    {
      "title": "Fırında Sebzeli Omlet",
      "description": "Hafif ve doyurucu.",
      "category": "kahvalti",
      "servings": 2,
      "cookingTimeMinutes": 25,
      "difficulty": "easy",
      "ingredients": [
        {"name": "Yumurta", "normalizedName": "yumurta", "quantity": 4, "unit": "adet", "source": "inventory"},
        {"name": "Domates", "normalizedName": "domates", "quantity": 1, "unit": null, "source": "inventory"},
        {"name": "Sivri biber", "normalizedName": "sivri biber", "quantity": 2, "unit": "adet", "source": "missing"},
        {"name": "Tuz", "normalizedName": "tuz", "quantity": null, "unit": null, "source": "pantry_assumption"}
      ],
      "steps": [
        {"order": 2, "instruction": "Yumurtaları çırp, sebzeleri ekle.", "timerSeconds": null},
        {"order": 1, "instruction": "Sebzeleri doğra.", "timerSeconds": 0},
        {"order": 3, "instruction": "180 derece fırında pişir.", "timerSeconds": 900}
      ],
      "missingIngredients": ["sivri biber"],
      "warnings": ["Yumurtayı iyice pişir.", "yumurtayı iyice pişir.", ""]
    }
    """

    @Test("A valid recipe is parsed with safe defaults")
    func validRecipe() throws {
        let result = try AIResponseParser.parseChef(Self.validRecipeJSON)
        let recipe = result.recipe
        #expect(recipe.id.hasPrefix("ai-"))
        #expect(recipe.isAiGenerated)
        #expect(recipe.title == "Fırında Sebzeli Omlet")
        #expect(recipe.summary == "Hafif ve doyurucu.")
        #expect(recipe.category == .kahvalti)
        #expect(recipe.difficulty == .easy)
        #expect(recipe.servings == 2)
        #expect(recipe.cookingTimeMinutes == 25)
        #expect(recipe.ingredients.map(\.name) == ["yumurta", "domates", "sivri biber", "tuz"])
        #expect(recipe.ingredients[1].quantity == 1)
        #expect(recipe.ingredients[1].unit == .adet)
        #expect(recipe.ingredients[3].quantity == nil)
        #expect(result.missingIngredients == ["sivri biber"])
        #expect(result.warnings == ["Yumurtayı iyice pişir."])
    }

    @Test("Steps are ordered and invalid timers dropped")
    func steps() throws {
        let recipe = try AIResponseParser.parseRecipe(Self.validRecipeJSON)
        #expect(recipe.steps.map(\.instruction) == [
            "Sebzeleri doğra.", "Yumurtaları çırp, sebzeleri ekle.", "180 derece fırında pişir."
        ])
        #expect(recipe.steps.map(\.timerSeconds) == [nil, nil, 900])
    }

    @Test("Each parse gets a unique ai- id")
    func uniqueIds() throws {
        let first = try AIResponseParser.parseRecipe(Self.validRecipeJSON)
        let second = try AIResponseParser.parseRecipe(Self.validRecipeJSON)
        #expect(first.id != second.id)
    }

    @Test("Fenced chef JSON is accepted")
    func fenced() throws {
        let recipe = try AIResponseParser.parseRecipe("```json\n\(Self.validRecipeJSON)\n```")
        #expect(recipe.title == "Fırında Sebzeli Omlet")
    }

    @Test("Pantry assumptions are only allowed for basic staples")
    func pantryAssumptions() throws {
        let json = """
        {"title":"Makarna","ingredients":[
          {"name":"makarna","source":"inventory"},
          {"name":"tuz","source":"pantry_assumption"},
          {"name":"karabiber","source":"pantry_assumption"},
          {"name":"tereyağı","source":"pantry_assumption"},
          {"name":"Ayçiçek yağı","source":"pantry_assumption"}
        ],"steps":["Makarnayı haşla."]}
        """
        let result = try AIResponseParser.parseChef(json)
        #expect(result.missingIngredients == ["tereyağı"])
        #expect(result.recipe.ingredients.map(\.name).contains("sıvı yağ"))
    }

    @Test("An 'inventory' claim is rejected when the pantry does not have it")
    func inventoryClaimChecked() throws {
        let json = """
        {"title":"Tavuk Sote","ingredients":[
          {"name":"tavuk göğsü","source":"inventory"},
          {"name":"biber","source":"inventory"},
          {"name":"tuz","source":"pantry_assumption"}
        ],"steps":["Pişir."]}
        """
        let result = try AIResponseParser.parseChef(json, pantry: ["Biber"])
        #expect(result.missingIngredients == ["tavuk göğsü"])
    }

    @Test("Ingredients without a source count as missing unless they are staples")
    func missingSource() throws {
        let json = #"{"title":"X","ingredients":[{"name":"Patates"},{"name":"Su"}],"steps":["Haşla."]}"#
        let result = try AIResponseParser.parseChef(json)
        #expect(result.missingIngredients == ["patates"])
    }

    @Test("Unknown enums fall back safely")
    func unknownEnums() throws {
        let json = #"{"title":"X","category":"brunch-ish","difficulty":"extreme","ingredients":[{"name":"elma"}],"steps":["Kes."]}"#
        let recipe = try AIResponseParser.parseRecipe(json)
        #expect(recipe.category == .anaYemek)
        #expect(recipe.difficulty == .medium)
    }

    @Test("English and Turkish enum spellings are mapped")
    func enumSynonyms() throws {
        let json = #"{"title":"X","category":"Dessert","difficulty":"Zor","ingredients":[{"name":"un"}],"steps":["Karıştır."]}"#
        let recipe = try AIResponseParser.parseRecipe(json)
        #expect(recipe.category == .tatli)
        #expect(recipe.difficulty == .hard)
    }

    @Test("Servings and time are clamped; missing values get defaults")
    func clamping() throws {
        let wild = #"{"title":"X","servings":400,"cookingTimeMinutes":-5,"ingredients":[{"name":"un"}],"steps":["Karıştır."]}"#
        let recipe = try AIResponseParser.parseRecipe(wild)
        #expect(recipe.servings == 12)
        #expect(recipe.cookingTimeMinutes == AIResponseParser.defaultCookingTime)

        let tiny = #"{"title":"X","servings":"0.2","cookingTimeMinutes":1,"ingredients":[{"name":"un"}],"steps":["Karıştır."]}"#
        let small = try AIResponseParser.parseRecipe(tiny)
        #expect(small.servings == 1)
        #expect(small.cookingTimeMinutes == 5)

        let huge = #"{"title":"X","cookingTimeMinutes":9999,"ingredients":[{"name":"un"}],"steps":["Karıştır."]}"#
        #expect(try AIResponseParser.parseRecipe(huge).cookingTimeMinutes == 300)
    }

    @Test("Missing title gets a fallback")
    func missingTitle() throws {
        let recipe = try AIResponseParser.parseRecipe(#"{"ingredients":[{"name":"un"}],"steps":["Karıştır."]}"#)
        #expect(recipe.title == "Sana Özel Tarif")
    }

    @Test("Unsafe ingredient quantities are dropped")
    func unsafeIngredientQuantities() throws {
        let json = #"{"title":"X","ingredients":[{"name":"un","quantity":-1,"unit":"g"},{"name":"şeker","quantity":2,"unit":"avuç"},{"name":"süt","quantity":1,"unit":"su bardağı"}],"steps":["Karıştır."]}"#
        let recipe = try AIResponseParser.parseRecipe(json)
        #expect(recipe.ingredients[0].quantity == nil)
        #expect(recipe.ingredients[1].quantity == nil)
        #expect(recipe.ingredients[1].unit == nil)
        #expect(recipe.ingredients[2].quantity == 1)
        #expect(recipe.ingredients[2].unit == .suBardagi)
    }

    @Test("Duplicate and empty ingredients are removed")
    func duplicateIngredients() throws {
        let json = #"{"title":"X","ingredients":[{"name":"Domates"},{"name":"domates"},{"name":""},{"name":"Domatesler"}],"steps":["Kes."]}"#
        let recipe = try AIResponseParser.parseRecipe(json)
        #expect(recipe.ingredients.map(\.name) == ["domates"])
    }

    @Test("No ingredients throws noIngredients")
    func noIngredients() {
        #expect(throws: AIResponseParsingError.noIngredients) {
            try AIResponseParser.parseChef(#"{"title":"X","ingredients":[],"steps":["Kes."]}"#)
        }
    }

    @Test("No usable steps throws noSteps")
    func noSteps() {
        #expect(throws: AIResponseParsingError.noSteps) {
            try AIResponseParser.parseChef(#"{"title":"X","ingredients":[{"name":"un"}],"steps":[{"instruction":"  "}]}"#)
        }
    }

    @Test("A refusal with only warnings throws refused")
    func refusal() {
        let json = #"{"title":"","ingredients":[],"steps":[],"warnings":["Alerji çakışması: yumurta"]}"#
        #expect(throws: AIResponseParsingError.refused(warnings: ["Alerji çakışması: yumurta"])) {
            try AIResponseParser.parseChef(json)
        }
    }

    @Test("Junk chef answers throw invalidJSON")
    func junkChef() {
        #expect(throws: AIResponseParsingError.invalidJSON) {
            try AIResponseParser.parseChef("Üzgünüm, tarif veremiyorum.")
        }
        #expect(throws: AIResponseParsingError.invalidJSON) {
            try AIResponseParser.parseChef(#"["not","an","object"]"#)
        }
    }

    @Test("Parsed recipe passes through the deterministic allergy guard")
    func allergyGuardStillApplies() throws {
        let recipe = try AIResponseParser.parseRecipe(Self.validRecipeJSON)
        #expect(AllergyGuard.allergens(in: recipe) == [.yumurta])
    }
}
