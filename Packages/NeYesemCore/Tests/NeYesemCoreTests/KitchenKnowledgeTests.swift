import Foundation
import Testing
@testable import NeYesemCore

@Suite("Technique guides")
struct TechniqueGuideTests {
    let guides: [TechniqueGuide]

    init() throws {
        guides = try TechniqueLibrary.loadBundled()
    }

    @Test("Bundled guides load with unique, slug-like ids")
    func uniqueIds() {
        #expect(guides.count >= 25)
        let ids = guides.map(\.id)
        #expect(Set(ids).count == ids.count)
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789-")
        for id in ids {
            #expect(!id.isEmpty && id.allSatisfy { allowed.contains($0) }, "bad id \(id)")
        }
    }

    @Test("Every guide is complete")
    func completeness() {
        for guide in guides {
            #expect(!guide.title.isEmpty, "\(guide.id) title")
            #expect(!guide.emoji.isEmpty, "\(guide.id) emoji")
            #expect(guide.summary.count >= 40, "\(guide.id) summary")
            #expect(guide.steps.count >= 4, "\(guide.id) steps")
            #expect(guide.steps.allSatisfy { !$0.text.isEmpty }, "\(guide.id) step text")
            #expect(guide.mistakes.count >= 3, "\(guide.id) mistakes")
            #expect(!guide.relatedIngredients.isEmpty, "\(guide.id) ingredients")
        }
    }

    @Test("Every group has at least one guide")
    func groupsCovered() {
        for group in TechniqueGroup.allCases {
            #expect(guides.contains { $0.group == group }, "\(group)")
        }
    }

    @Test("Pilaf recipes link to the pilaf guide")
    func relevantForPilaf() {
        let recipe = Recipe(
            id: "test-pilav", title: "Tereyağlı Pirinç Pilavı", summary: "", category: .anaYemek,
            cookingTimeMinutes: 30, difficulty: .easy, servings: 4,
            ingredients: [RecipeIngredient(name: "pirinç")],
            steps: [RecipeStep(instruction: "Pirinci ılık suda ıslat ve yıka.")]
        )
        let relevant = TechniqueLibrary.relevant(for: recipe, in: guides)
        #expect(relevant.first?.id == "pirinc-pilavi")
        #expect(relevant.count <= 2)
    }

    @Test("A single passing mention in the steps is not enough")
    func weakMatchIgnored() {
        let guide = TechniqueGuide(id: "g", title: "G", emoji: "x", group: .temel, summary: "s",
                                   steps: [], stepKeywords: ["kavur"])
        let recipe = Recipe(
            id: "r", title: "Limonata", summary: "", category: .icecek, cookingTimeMinutes: 5,
            difficulty: .easy, servings: 1, ingredients: [], steps: [RecipeStep(instruction: "Biraz kavur.")]
        )
        #expect(TechniqueLibrary.relevant(for: recipe, in: [guide]).isEmpty)
        #expect(TechniqueLibrary.relevant(for: recipe, in: [guide], limit: 0).isEmpty)
    }

    @Test("Keywords match at word starts only, ignoring accents")
    func wordStartMatching() {
        let text = TechniqueLibrary.searchable("Kekikli Tavuk, 180 °C fırında")
        #expect(TechniqueLibrary.containsWordStart(text, "kekik"))
        #expect(!TechniqueLibrary.containsWordStart(text, "kik"))
        #expect(TechniqueLibrary.containsWordStart(text, "FIRIN"))
        #expect(TechniqueLibrary.containsWordStart(text, "°c"))
    }

    @Test("Search finds guides by title or ingredient")
    func search() {
        #expect(TechniqueLibrary.search("", in: guides).count == guides.count)
        #expect(TechniqueLibrary.search("serbet", in: guides).contains { $0.id == "serbet-kivami" })
        #expect(TechniqueLibrary.search("zzzz", in: guides).isEmpty)
    }

    @Test("Guides know their related ingredients")
    func mentionsIngredient() throws {
        let pilaf = try #require(guides.first { $0.id == "pirinc-pilavi" })
        #expect(pilaf.mentions(ingredient: "Pirinç"))
        #expect(!pilaf.mentions(ingredient: "balık"))
    }

    @Test("Bundled recipes mostly get a technique suggestion")
    func catalogCoverage() throws {
        let recipes = try RecipeCatalog.loadBundled()
        let linked = recipes.filter { !TechniqueLibrary.relevant(for: $0, in: guides).isEmpty }
        #expect(linked.count * 2 >= recipes.count)
    }
}

@Suite("Ingredient encyclopedia")
struct IngredientGuideTests {
    let guides: [IngredientGuide]

    init() throws {
        guides = try IngredientGuideLibrary.loadBundled()
    }

    @Test("Bundled entries load, are unique and mostly have notes")
    func bundled() {
        #expect(guides.count >= 100)
        let names = guides.map { TextNormalizer.normalize($0.name) }
        #expect(Set(names).count == names.count)
        #expect(guides.filter(\.hasNotes).count >= 60)
    }

    @Test("Lookup works in any spelling")
    func lookup() {
        #expect(IngredientGuideLibrary.guide(for: "DOMATES", in: guides)?.name == "domates")
        #expect(IngredientGuideLibrary.guide(for: "Sızma zeytinyağı", in: guides)?.name == "zeytinyağı")
        #expect(IngredientGuideLibrary.guide(for: "Mor Soğan", in: guides)?.name == "mor soğan")
        #expect(IngredientGuideLibrary.guide(for: "", in: guides) == nil)
    }

    @Test("Search is accent-insensitive and alphabetical")
    func search() {
        let results = IngredientGuideLibrary.search("sogan", in: guides).map(\.name)
        #expect(results.contains("soğan"))
        #expect(results.contains("mor soğan"))
        #expect(results == results.sorted { TurkishCollation.areInIncreasingOrder($0, $1) })
    }

    @Test("Recipes using an ingredient exclude distinct foods")
    func recipesUsing() {
        let menemen = Recipe(
            id: "m", title: "Menemen", summary: "", category: .kahvalti, cookingTimeMinutes: 20,
            difficulty: .easy, servings: 2,
            ingredients: [RecipeIngredient(name: "domates"), RecipeIngredient(name: "pul biber", isOptional: true)],
            steps: []
        )
        #expect(IngredientGuideLibrary.recipes(using: "Domates", in: [menemen]).count == 1)
        #expect(IngredientGuideLibrary.recipes(using: "biber", in: [menemen]).isEmpty)
        #expect(IngredientGuideLibrary.recipes(using: "", in: [menemen]).isEmpty)
    }
}

@Suite("Curated collections")
struct CuratedCollectionTests {
    static func recipe(_ id: String, minutes: Int = 20, category: RecipeCategory = .anaYemek,
                       occasions: [RecipeOccasion] = [], region: CuisineRegion? = nil) -> Recipe {
        Recipe(id: id, title: id, summary: "", category: category, cookingTimeMinutes: minutes,
               difficulty: .easy, servings: 2, ingredients: [], steps: [], occasions: occasions, region: region)
    }

    @Test("Bundled collections are valid and non-empty against the catalog")
    func bundled() throws {
        let collections = try CuratedContentProvider.loadBundled()
        let catalog = try RecipeCatalog.loadBundled()
        let catalogIds = Set(catalog.map(\.id))
        #expect(collections.count >= 12)
        for collection in collections {
            #expect(collection.isValid)
            #expect(collection.recipeIds.allSatisfy { catalogIds.contains($0) }, "\(collection.id) pins")
            #expect(collection.recipes(from: catalog).count >= 5, "\(collection.id) too small")
        }
    }

    @Test("Pinned recipes come first, then rule matches, without duplicates")
    func ordering() {
        let catalog = [
            Self.recipe("a", occasions: [.kis]),
            Self.recipe("b", occasions: [.yaz]),
            Self.recipe("c", occasions: [.kis])
        ]
        let collection = CuratedCollection(id: "x", title: "X", recipeIds: ["c", "missing", "c"],
                                           rule: CuratedCollectionRule(occasions: [.kis]))
        #expect(collection.recipes(from: catalog).map(\.id) == ["c", "a"])
    }

    @Test("Rules combine like the search filter and respect the limit")
    func ruleAndLimit() {
        let catalog = [
            Self.recipe("quick-soup", minutes: 20, category: .corba),
            Self.recipe("slow-soup", minutes: 90, category: .corba),
            Self.recipe("quick-main", minutes: 15, category: .anaYemek)
        ]
        let rule = CuratedCollectionRule(categories: [.corba], maxMinutes: 30)
        #expect(CuratedCollection(id: "q", title: "Q", rule: rule).recipes(from: catalog).map(\.id) == ["quick-soup"])
        let limited = CuratedCollection(id: "l", title: "L", rule: CuratedCollectionRule(maxMinutes: 100), limit: 2)
        #expect(limited.recipes(from: catalog).count == 2)
    }

    @Test("Empty rules and missing titles are invalid")
    func validity() {
        #expect(!CuratedCollection(id: "e", title: "E", rule: CuratedCollectionRule()).isValid)
        #expect(!CuratedCollection(id: "e", title: "", recipeIds: ["a"]).isValid)
        #expect(CuratedCollection(id: "e", title: "E", recipeIds: ["a"]).isValid)
        #expect(CuratedCollectionRule(maxMinutes: 0).isEmpty)
    }

    @Test("Remote JSON overrides bundled content, skipping bad entries and unknown values")
    func remoteOverride() {
        let bundled = [CuratedCollection(id: "b", title: "Bundled", recipeIds: ["a"])]
        let json = """
        [
          {"id": "r1", "title": "Remote", "emoji": "🎉", "rule": {"occasions": ["bayram", "uzayli"], "regions": ["mars"]}},
          {"id": "r1", "title": "Duplicate", "recipeIds": ["a"]},
          {"title": "No id"},
          {"id": "r2", "title": "Empty rule", "rule": {"occasions": ["uzayli"]}}
        ]
        """
        let result = CuratedContentProvider.collections(remoteJSON: json, bundled: bundled)
        #expect(result.map(\.id) == ["r1"])
        #expect(result.first?.rule?.occasions == [.bayram])
        #expect(result.first?.rule?.regions.isEmpty == true)
    }

    @Test("Missing, empty or broken remote JSON falls back to bundled")
    func remoteFallback() {
        let bundled = [CuratedCollection(id: "b", title: "Bundled", recipeIds: ["a"])]
        #expect(CuratedContentProvider.collections(remoteJSON: nil, bundled: bundled) == bundled)
        #expect(CuratedContentProvider.collections(remoteJSON: "  ", bundled: bundled) == bundled)
        #expect(CuratedContentProvider.collections(remoteJSON: "{not json", bundled: bundled) == bundled)
        #expect(CuratedContentProvider.collections(remoteJSON: "[]", bundled: bundled) == bundled)
        #expect(CuratedContentProvider.collections(remoteJSON: "{\"id\": \"x\"}", bundled: bundled) == bundled)
    }
}

@Suite("Kitchen converter")
struct KitchenConverterTests {
    static func rounded(_ value: Double?) -> Double? {
        value.map { ($0 * 1000).rounded() / 1000 }
    }

    @Test("Household measures convert by volume")
    func volume() {
        #expect(KitchenConverter.convert(1, from: .suBardagi, to: .mililitre) == 200)
        #expect(KitchenConverter.convert(1, from: .suBardagi, to: .yemekKasigi).map { ($0 * 100).rounded() } == 1333)
        #expect(Self.rounded(KitchenConverter.convert(2, from: .cayBardagi, to: .suBardagi)) == 1)
        #expect(KitchenConverter.convert(1, from: .kahveFincani, to: .mililitre) == 70)
        #expect(KitchenConverter.convert(3, from: .cayKasigi, to: .yemekKasigi) == 1)
    }

    @Test("Volume and weight convert with known densities")
    func weight() {
        #expect(Self.rounded(KitchenConverter.convert(1, from: .suBardagi, to: .gram, ingredient: "un")) == 110)
        #expect(Self.rounded(KitchenConverter.convert(170, from: .gram, to: .suBardagi, ingredient: "toz şeker")) == 1)
        let butter = KitchenConverter.convert(1, from: .yemekKasigi, to: .gram, ingredient: "Tereyağı")
        #expect(butter.map { $0.rounded() } == 14)
        #expect(Self.rounded(KitchenConverter.convert(1, from: .suBardagi, to: .gram, ingredient: "kırmızı mercimek")) == 170)
    }

    @Test("Unknown densities, missing ingredients and bad values give nil")
    func invalid() {
        #expect(KitchenConverter.convert(1, from: .suBardagi, to: .gram) == nil)
        #expect(KitchenConverter.convert(1, from: .suBardagi, to: .gram, ingredient: "zzz") == nil)
        #expect(KitchenConverter.convert(-1, from: .suBardagi, to: .mililitre) == nil)
        #expect(KitchenConverter.convert(.nan, from: .suBardagi, to: .mililitre) == nil)
        #expect(KitchenConverter.convert(5, from: .gram, to: .gram) == 5)
    }

    @Test("Every picker ingredient has a density")
    func pickerIngredients() {
        for name in KitchenConverter.commonIngredients {
            #expect(KitchenConverter.density(for: name) != nil, "\(name)")
        }
    }

    @Test("Oven table is ordered and fan ovens run 20 °C lower")
    func oven() {
        let celsius = OvenTemperatures.table.map(\.celsius)
        #expect(celsius == celsius.sorted())
        #expect(OvenTemperatures.table.allSatisfy { $0.fanCelsius == $0.celsius - 20 })
        #expect(OvenTemperatures.fahrenheit(fromCelsius: 180) == 356)
        #expect(OvenTemperatures.nearest(toCelsius: 185)?.celsius == 180)
        #expect(OvenTemperatures.nearest(toCelsius: 500)?.gasMark == "9")
    }
}
