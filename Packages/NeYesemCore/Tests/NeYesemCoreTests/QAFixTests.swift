import Foundation
import Testing
@testable import NeYesemCore

// Regression tests for the QA audit fixes. Shared helpers (`item`, `recipe`, `fixedDate`, `menemen`)
// live in RecipeEngineTests.swift.

private func titled(_ title: String, _ ingredients: [RecipeIngredient] = [], minutes: Int = 20) -> Recipe {
    Recipe(
        id: title,
        title: title,
        summary: "",
        category: .anaYemek,
        cookingTimeMinutes: minutes,
        difficulty: .easy,
        servings: 2,
        ingredients: ingredients,
        steps: [RecipeStep(instruction: "Pişir.")]
    )
}

private func stock(
    _ name: String,
    _ quantity: Double?,
    _ unit: MeasureUnit?,
    createdAt: Date,
    brand: String? = nil
) -> InventoryItem {
    InventoryItem(
        normalizedName: TextNormalizer.normalizeIngredient(name),
        displayName: TextNormalizer.capitalizedTurkish(name),
        quantity: quantity,
        unit: unit,
        category: CategoryGuesser.guess(name),
        brand: brand,
        source: .manual,
        createdAt: createdAt,
        updatedAt: createdAt
    )
}

// MARK: - 1. Allergen keyword matching (CRITICAL)

private let suffixedAllergenCases: [(String, Allergen)] = [
        ("sütlü çikolata", .sut),
        ("sütlaç", .sut),
        ("Pınar Süt.", .sut),
        ("kefir", .sut),
        ("mozzarella peyniri", .sut),
        ("parmesan", .sut),
        ("krem şanti", .sut),
        ("lor", .sut),
        ("köy yoğurdu", .sut),
        ("fındıklı gofret", .kuruyemis),
        ("fındıklı gofret", .gluten),
        ("yer fıstığı", .kuruyemis),
        ("antep fıstıklı baklava", .kuruyemis),
        ("kuruyemiş karışımı", .kuruyemis),
        ("pekan cevizi", .kuruyemis),
        ("alabalık", .balik),
        ("alabalığı", .balik),
        ("ton balığı", .balik),
        ("palamut", .balik),
        ("lüfer", .balik),
        ("sardalye", .balik),
        ("ançüez", .balik),
        ("mezgit", .balik),
        ("ahtapot", .kabuklu),
        ("istiridye", .kabuklu),
        ("kerevit", .kabuklu),
        ("buğday unu", .gluten),
        ("tam buğday unu", .gluten),
        ("unlu mamul", .gluten),
        ("un", .gluten),
        ("yulaf ezmesi", .gluten),
        ("kraker", .gluten),
        ("galeta", .gluten),
        ("börek", .gluten),
        ("milföy hamuru", .gluten),
        ("köy ekmeği", .gluten),
        ("kek", .gluten),
        ("bira", .gluten),
        ("simit", .gluten),
        ("simit", .susam),
        ("tahinli helva", .susam),
        ("yumurtalı", .yumurta),
        ("soya sosu", .soya)
    ]

@Suite("QA: AllergyGuard keyword matching")
struct QAAllergenMatchingTests {
    @Test("Turkish suffixed forms and new keywords are detected", arguments: suffixedAllergenCases)
    func detectsAllergen(name: String, allergen: Allergen) {
        // Act
        let found = AllergyGuard.allergens(inIngredientNamed: name)

        // Assert
        #expect(found.contains(allergen), "'\(name)' should contain \(allergen)")
    }

    @Test("Prefix matching does not create false positives", arguments: [(String, Allergen)]([
        ("uskumru", .gluten),
        ("kekik", .gluten),
        ("arpacık soğan", .gluten),
        ("biraz tuz", .gluten),
        ("karabuğday", .gluten),
        ("tuzsuz tereyağı", .gluten),
        ("pirinç unu", .gluten),
        ("mısır unu", .gluten),
        ("badem unu", .gluten),
        ("glutensiz makarna", .gluten),
        ("badem sütü", .sut),
        ("hindistan cevizi sütü", .sut),
        ("sütsüz çikolata", .sut),
        ("mantar", .gluten),
        ("barbunya", .balik),
        ("domates", .gluten)
    ]))
    func noFalsePositive(name: String, allergen: Allergen) {
        // Act
        let found = AllergyGuard.allergens(inIngredientNamed: name)

        // Assert
        #expect(!found.contains(allergen), "'\(name)' should not contain \(allergen)")
    }

    @Test("Nut flour is gluten-free but still a nut")
    func almondFlour() {
        // Act
        let found = AllergyGuard.allergens(inIngredientNamed: "badem unu")

        // Assert
        #expect(found == [.kuruyemis])
    }

    @Test("Bundled sütlaç (with pirinç unu) is not flagged as gluten")
    func catalogRiceFlour() throws {
        // Arrange
        let recipes = try RecipeCatalog.loadBundled()
        let sutlac = try #require(recipes.first { $0.id == "sutlac" })

        // Act
        let found = AllergyGuard.allergens(in: sutlac)

        // Assert
        #expect(found == [.sut])
    }
}

// MARK: - 2. Lenient display filter vs strict detection (M11)

@Suite("QA: AllergyGuard alternatives and optional ingredients")
struct QAAllergenAlternativesTests {
    let butterDish = titled("Pilav", [
        RecipeIngredient(name: "pirinç"),
        RecipeIngredient(name: "tereyağı", alternatives: ["zeytinyağı"]),
        RecipeIngredient(name: "kaşar peyniri", isOptional: true)
    ])
    let milkDish = titled("Muhallebi", [RecipeIngredient(name: "süt"), RecipeIngredient(name: "şeker")])

    @Test("Required allergen with a safe alternative keeps the recipe visible")
    func safeAlternativeKeepsRecipe() {
        // Act
        let isSafe = AllergyGuard.isSafe(butterDish, for: [.sut])

        // Assert
        #expect(isSafe)
    }

    @Test("Strict detection still reports allergens in alternatives and optional ingredients")
    func strictStillReports() {
        // Act
        let strict = AllergyGuard.allergens(in: butterDish)

        // Assert
        #expect(strict.contains(.sut))
        #expect(AllergyGuard.allergens(in: menemen).contains(.sut))
    }

    @Test("Required allergen without a safe alternative hides the recipe")
    func requiredWithoutAlternativeIsUnsafe() {
        // Act
        let isSafe = AllergyGuard.isSafe(milkDish, for: [.sut])

        // Assert
        #expect(!isSafe)
        #expect(AllergyGuard.substitutions(in: milkDish, avoiding: [.sut]).isEmpty)
    }

    @Test("Optional allergen ingredient does not hide the recipe")
    func optionalIgnored() {
        // Arrange
        let salad = titled("Salata", [
            RecipeIngredient(name: "domates"),
            RecipeIngredient(name: "ceviz", isOptional: true)
        ])

        // Act
        let isSafe = AllergyGuard.isSafe(salad, for: [.kuruyemis])

        // Assert
        #expect(isSafe)
    }

    @Test("Substitutions list the swap for required and the skip for optional ingredients")
    func substitutions() {
        // Act
        let swaps = AllergyGuard.substitutions(in: butterDish, avoiding: [.sut])

        // Assert
        #expect(swaps == [
            AllergenSubstitution(ingredient: "tereyağı", alternative: "zeytinyağı", allergens: [.sut]),
            AllergenSubstitution(ingredient: "kaşar peyniri", alternative: nil, allergens: [.sut])
        ])
    }

    @Test("No allergies means everything is safe and nothing needs substitution")
    func noAllergies() {
        #expect(AllergyGuard.isSafe(milkDish, for: Set<Allergen>()))
        #expect(AllergyGuard.isSafe(milkDish, for: UserPreferences.empty))
        #expect(AllergyGuard.substitutions(in: milkDish, avoiding: []).isEmpty)
    }

    @Test("RecipeFilter uses the lenient rule: menemen stays for milk allergy, muhallebi goes")
    func filterUsesLenientRule() {
        // Arrange
        let matches = RecipeMatcher().rank([menemen, milkDish], inventory: [])
        let prefs = UserPreferences(allergies: [.sut])

        // Act
        let result = RecipeFilter(excludeAllergens: true).apply(matches, preferences: prefs)

        // Assert
        #expect(result.map(\.recipe.id) == ["menemen"])
    }
}

// MARK: - 3. Always-available staples and ingredient families (H5)

@Suite("QA: RecipeMatcher staples and families")
struct QAIngredientFamilyTests {
    let matcher = RecipeMatcher()

    @Test("Salt and water are always available by default")
    func saltAndWaterFree() {
        // Arrange
        let soup = titled("Çorba", [
            RecipeIngredient(name: "mercimek"), RecipeIngredient(name: "su"), RecipeIngredient(name: "tuz")
        ])

        // Act
        let match = matcher.match(soup, inventory: [item("mercimek")])

        // Assert
        #expect(matcher.alwaysAvailable == ["su", "tuz"])
        #expect(match.tier == .canCookNow)
        #expect(match.ownedCount == 1)
    }

    @Test("Pantry product names map to recipe names", arguments: [(String, String)]([
        ("Tam Yağlı Süt", "süt"),
        ("Yarım yağlı süt", "süt"),
        ("Laktozsuz Süt", "süt"),
        ("Yulaf Ezmesi", "yulaf"),
        ("Yeşil Soğan", "taze soğan"),
        ("Ton Balığı Konservesi", "ton balığı")
    ]))
    func synonyms(input: String, expected: String) {
        #expect(TextNormalizer.normalizeIngredient(input) == expected)
    }

    @Test("Generic and specific names of the same food match", arguments: [(String, String)]([
        ("tavuk", "tavuk göğsü"),
        ("tavuk", "tavuk but"),
        ("tavuk göğsü", "tavuk"),
        ("mercimek", "kırmızı mercimek"),
        ("peynir", "beyaz peynir"),
        ("biber", "sivri biber"),
        ("salça", "domates salçası"),
        ("elma sirkesi", "sirke"),
        ("tam yağlı süt", "süt"),
        ("yeşil soğan", "taze soğan"),
        ("süzme yoğurt", "yoğurt")
    ]))
    func familyMatches(pantry: String, recipeName: String) {
        #expect(IngredientMatcher.matches(pantry: pantry, recipe: recipeName))
    }

    @Test("Different foods that share a word do not match", arguments: [(String, String)]([
        ("biber", "pul biber"),
        ("soğan", "taze soğan"),
        ("un", "pirinç unu"),
        ("domates", "domates salçası"),
        ("biber", "biber salçası"),
        ("yeşil mercimek", "kırmızı mercimek"),
        ("balık", "ton balığı"),
        ("tavuk", "tavuk suyu"),
        ("taze fasulye", "kuru fasulye")
    ]))
    func familyRejects(pantry: String, recipeName: String) {
        #expect(!IngredientMatcher.matches(pantry: pantry, recipe: recipeName))
    }

    @Test("Generic pantry items cook recipes that need a specific variety")
    func matcherUsesFamilies() {
        // Arrange
        let soup = titled("Mercimek Çorbası", [RecipeIngredient(name: "kırmızı mercimek"), RecipeIngredient(name: "soğan")])
        let chicken = titled("Tavuk Sote", [RecipeIngredient(name: "tavuk göğsü")])
        let spicy = titled("Acılı", [RecipeIngredient(name: "pul biber")])

        // Act
        let soupMatch = matcher.match(soup, inventory: [item("Mercimek"), item("Kırmızı soğan")])
        let chickenMatch = matcher.match(chicken, inventory: [item("Tavuk")])
        let spicyMatch = matcher.match(spicy, inventory: [item("biber")])

        // Assert
        #expect(soupMatch.tier == .canCookNow)
        #expect(chickenMatch.tier == .canCookNow)
        #expect(spicyMatch.missing.map(\.name) == ["pul biber"])
    }
}

// MARK: - 4. Brands, punctuation and fallback (M10, LOW)

@Suite("QA: TextNormalizer brands and punctuation")
struct QANormalizationTests {
    @Test("Leading brand names are removed", arguments: [(String, String)]([
        ("Pınar Süt", "süt"),
        ("Sütaş Ayran", "ayran"),
        ("Nuh'un Ankara Makarna", "makarna"),
        ("Torku Tereyağı", "tereyağı"),
        ("Tat Salça", "domates salçası"),
        ("Barilla Spagetti", "makarna"),
        ("Pınar Sek Süt", "süt"),
        ("Eti", "eti"),
        ("dana eti", "dana eti")
    ]))
    func brands(input: String, expected: String) {
        #expect(TextNormalizer.normalizeIngredient(input) == expected)
    }

    @Test("Unknown leading words fall back to the longest known ingredient at the end", arguments: [(String, String)]([
        ("Marketim süt", "süt"),
        ("organik domates", "domates"),
        ("acı sivri biber", "sivri biber"),
        ("keçi peyniri", "keçi peyniri")
    ]))
    func fallback(input: String, expected: String) {
        #expect(TextNormalizer.normalizeIngredient(input) == expected)
    }

    @Test("Punctuation is stripped", arguments: [(String, String)]([
        ("Süt.", "süt"),
        ("süt,", "süt"),
        ("(Yoğurt)", "yoğurt"),
        ("domates!", "domates")
    ]))
    func punctuation(input: String, expected: String) {
        #expect(TextNormalizer.normalizeIngredient(input) == expected)
    }

    @Test("normalizeIngredient is idempotent", arguments: [
        "Pınar Süt", "Nuh'un Ankara Makarna", "acı sivri biber", "Tam Yağlı Süt", "eti", "zzz bilinmeyen", "Süt."
    ])
    func idempotent(input: String) {
        let once = TextNormalizer.normalizeIngredient(input)
        #expect(TextNormalizer.normalizeIngredient(once) == once)
    }
}

// MARK: - 5. Inventory merging (M4)

@Suite("QA: InventoryMerger keeps known quantities")
struct QAInventoryMergerTests {
    let earlier = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("Unknown existing quantity takes the new known quantity")
    func existingUnknown() {
        // Arrange
        let existing = [stock("süt", nil, nil, createdAt: earlier)]

        // Act
        let merged = InventoryMerger.adding(stock("süt", 2, .litre, createdAt: fixedDate), to: existing, at: fixedDate)

        // Assert
        #expect(merged.count == 1)
        #expect(merged[0].quantity == 2)
        #expect(merged[0].unit == .litre)
    }

    @Test("Unknown new quantity keeps the existing known quantity")
    func newUnknown() {
        // Arrange
        let existing = [stock("süt", 1, .litre, createdAt: earlier)]

        // Act
        let merged = InventoryMerger.adding(stock("süt", nil, nil, createdAt: fixedDate), to: existing, at: fixedDate)

        // Assert
        #expect(merged[0].quantity == 1)
        #expect(merged[0].unit == .litre)
    }

    @Test("A merge refreshes createdAt and updatedAt to the merge time and keeps the id")
    func refreshesCreatedAt() {
        // Arrange
        let existing = [stock("yoğurt", 500, .gram, createdAt: earlier)]

        // Act
        let merged = InventoryMerger.adding(stock("yoğurt", 500, .gram, createdAt: fixedDate), to: existing, at: fixedDate)

        // Assert
        #expect(merged[0].id == existing[0].id)
        #expect(merged[0].createdAt == fixedDate)
        #expect(merged[0].updatedAt == fixedDate)
        #expect(merged[0].quantity == 1000)
        #expect(existing[0].createdAt == earlier)
    }

    @Test("0,7 L + 300 ml is exactly 1 L and formats as '1 L'")
    func floatingPointCleaned() {
        // Arrange
        let existing = [stock("süt", 0.7, .litre, createdAt: earlier)]

        // Act
        let merged = InventoryMerger.adding(stock("süt", 300, .mililitre, createdAt: fixedDate), to: existing, at: fixedDate)

        // Assert
        #expect(merged[0].quantity == 1)
        #expect(QuantityFormatter.format(merged[0].quantity, merged[0].unit) == "1 L")
    }

    @Test("Brand is kept from whichever side knows it")
    func brandKept() {
        // Arrange
        let existing = [stock("süt", 1, .litre, createdAt: earlier)]

        // Act
        let merged = InventoryMerger.adding(
            stock("süt", 1, .litre, createdAt: fixedDate, brand: "Pınar"), to: existing, at: fixedDate
        )

        // Assert
        #expect(merged[0].brand == "Pınar")
    }
}

// MARK: - 6. Turkish ordering and search (M5)

@Suite("QA: Turkish ordering and search")
struct QATurkishTextTests {
    @Test("Ranking ties are ordered by the Turkish alphabet")
    func turkishRankingOrder() {
        // Arrange
        let recipes = ["İrmik", "Dolma", "Çorba", "Ispanak", "Cacık", "Helva"].map { titled($0) }

        // Act
        let ranked = RecipeMatcher().rank(recipes, inventory: [])

        // Assert
        #expect(ranked.map(\.recipe.title) == ["Cacık", "Çorba", "Dolma", "Helva", "Ispanak", "İrmik"])
    }

    @Test("TurkishCollation puts ç after c, ğ after g, ö after o, ş after s, ü after u")
    func collation() {
        #expect(TurkishCollation.areInIncreasingOrder("cacık", "çorba"))
        #expect(TurkishCollation.areInIncreasingOrder("çorba", "dolma"))
        #expect(TurkishCollation.areInIncreasingOrder("gül", "ğ"))
        #expect(TurkishCollation.areInIncreasingOrder("ot", "ördek"))
        #expect(TurkishCollation.areInIncreasingOrder("ördek", "pasta"))
        #expect(TurkishCollation.areInIncreasingOrder("su", "şeker"))
        #expect(TurkishCollation.areInIncreasingOrder("un", "üzüm"))
        #expect(TurkishCollation.compare("süt", "süt") == .orderedSame)
    }

    @Test("Search ignores case and Turkish diacritics", arguments: [(String, String, Bool)]([
        ("Çiğ Köfte", "cig kofte", true),
        ("Işık", "isik", true),
        ("İrmik Helvası", "IRMIK helvasi", true),
        ("Sütlaç", "sutlac", true),
        ("Menemen", "", true),
        ("Menemen", "pilav", false)
    ]))
    func search(text: String, query: String, expected: Bool) {
        #expect(TextSearch.matches(text, query: query) == expected)
    }

    @Test("RecipeFilter search is diacritic-insensitive on titles and ingredients")
    func filterSearch() {
        // Arrange
        let sutlac = titled("Sütlaç", [RecipeIngredient(name: "süt"), RecipeIngredient(name: "pirinç")])
        let matches = RecipeMatcher().rank([sutlac, menemen], inventory: [])

        // Act
        let byTitle = RecipeFilter(searchText: "sutlac").apply(matches, preferences: .empty)
        let byIngredient = RecipeFilter(searchText: "pirinc").apply(matches, preferences: .empty)

        // Assert
        #expect(byTitle.map(\.recipe.id) == ["Sütlaç"])
        #expect(byIngredient.map(\.recipe.id) == ["Sütlaç"])
    }
}

// MARK: - 7. Quantity parsing and formatting (LOW)

@Suite("QA: QuantityParser thousands and punctuation")
struct QAQuantityTests {
    @Test("Dot followed by three digits is a thousands separator for g and ml", arguments: [(String, ParsedItem)]([
        ("1.000 g un", ParsedItem(name: "un", quantity: 1, unit: .kilogram)),
        ("2.000g un", ParsedItem(name: "un", quantity: 2, unit: .kilogram)),
        ("1.500 ml süt", ParsedItem(name: "süt", quantity: 1.5, unit: .litre)),
        ("1.5 kg domates", ParsedItem(name: "domates", quantity: 1.5, unit: .kilogram)),
        ("500 g peynir", ParsedItem(name: "peynir", quantity: 500, unit: .gram)),
        ("Süt, 2L", ParsedItem(name: "süt", quantity: 2, unit: .litre))
    ]))
    func parses(input: String, expected: ParsedItem) {
        #expect(QuantityParser.parse(input) == expected)
    }

    @Test("Formatting re-checks for whole numbers after rounding")
    func formatting() {
        #expect(QuantityFormatter.format(0.9999999999999999, .litre) == "1 L")
        #expect(QuantityFormatter.format(1.999, .kilogram) == "2 kg")
        #expect(QuantityFormatter.format(1.25, .kilogram) == "1,25 kg")
        #expect(QuantityFormatter.format(0.5, .litre) == "0,5 L")
    }
}

// MARK: - 8. Time filter buckets (LOW)

@Suite("QA: TimeFilter buckets")
struct QATimeFilterTests {
    @Test("31–44 minute recipes now fall into the longest bucket", arguments: [31, 40, 44, 45, 90])
    func longBucket(minutes: Int) {
        #expect(TimeFilter.fortyFivePlus.accepts(minutes))
    }

    @Test("Every duration from 1 to 300 minutes fits at least one bucket")
    func contiguous() {
        let uncovered = (1...300).filter { minutes in !TimeFilter.allCases.contains { $0.accepts(minutes) } }
        #expect(uncovered.isEmpty)
        #expect(!TimeFilter.fortyFivePlus.accepts(30))
        #expect(TimeFilter.fortyFivePlus.displayName == "30+ dk")
    }
}

// MARK: - 9. Dataset (recipes.json)

@Suite("QA: recipe dataset timing")
struct QADatasetTests {
    @Test("Pirinç pilavı cooking time covers its timed steps")
    func pilafTime() throws {
        // Arrange
        let recipes = try RecipeCatalog.loadBundled()
        let pilaf = try #require(recipes.first { $0.id == "pirinc-pilavi" })

        // Act
        let timedMinutes = pilaf.steps.compactMap(\.timerSeconds).reduce(0, +) / 60

        // Assert
        #expect(pilaf.cookingTimeMinutes >= timedMinutes)
        #expect(pilaf.cookingTimeMinutes == 50)
    }
}
