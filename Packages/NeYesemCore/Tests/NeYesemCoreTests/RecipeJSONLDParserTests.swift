import Foundation
import Testing
@testable import NeYesemCore

private func page(head: String = "", body: String = "<p>Merhaba</p>") -> String {
    "<!DOCTYPE html><html><head><title>Tarif</title>\(head)</head><body>\(body)</body></html>"
}

private let plainRecipeJSON = """
{
  "@context": "https://schema.org",
  "@type": "Recipe",
  "name": "Mercimek &amp; Bulgur Köftesi",
  "description": "Annemin tarifi.",
  "recipeYield": "6 kişilik",
  "totalTime": "PT1H15M",
  "recipeCategory": "Aperatif",
  "recipeIngredient": ["2 su bardağı kırmızı mercimek", "1 su bardağı ince bulgur", "1 tatlı kaşığı tuz"],
  "recipeInstructions": "Mercimeği haşla.\\nBulguru ekle ve demlendir.\\nYoğurup şekil ver."
}
"""

@Suite("RecipeJSONLDParser")
struct RecipeJSONLDParserTests {
    @Test("Plain Recipe object with string instructions")
    func plainRecipe() throws {
        let html = page(head: "<script type=\"application/ld+json\">\(plainRecipeJSON)</script>")
        let data = try #require(RecipeJSONLDParser.parse(html: html))
        #expect(data.title == "Mercimek & Bulgur Köftesi")
        #expect(data.summary == "Annemin tarifi.")
        #expect(data.servings == 6)
        #expect(data.totalMinutes == 75)
        #expect(data.ingredientLines.count == 3)
        #expect(data.steps == ["Mercimeği haşla.", "Bulguru ekle ve demlendir.", "Yoğurup şekil ver."])
        #expect(data.categoryHints == ["Aperatif"])
        #expect(data.isUsable)
    }

    @Test("@graph with HowToStep and HowToSection instructions; prep + cook time")
    func graphRecipe() throws {
        let json = """
        {"@context":"https://schema.org","@graph":[
          {"@type":"WebSite","name":"Site"},
          {"@type":["Recipe","NewsArticle"],"name":"Fırında Tavuk",
           "recipeYield":["4","4 porsiyon"],
           "prepTime":"PT15M","cookTime":"PT45M",
           "recipeIngredient":["500 g tavuk but","2 adet patates"],
           "recipeInstructions":[
             {"@type":"HowToSection","name":"Hazırlık","itemListElement":[
               {"@type":"HowToStep","text":"Fırını 200 dereceye ısıt."},
               {"@type":"HowToStep","text":"<p>Tavukları marine et.</p>"}
             ]},
             {"@type":"HowToStep","name":"Pişir","text":"1. 45 dakika pişir."}
           ]}
        ]}
        """
        let html = page(head: "<SCRIPT type='application/ld+json' class=\"yoast\">\(json)</SCRIPT>")
        let data = try #require(RecipeJSONLDParser.parse(html: html))
        #expect(data.title == "Fırında Tavuk")
        #expect(data.servings == 4)
        #expect(data.totalMinutes == 60)
        #expect(data.steps == ["Fırını 200 dereceye ısıt.", "Tavukları marine et.", "45 dakika pişir."])
    }

    @Test("Top-level array, other script blocks and a non-recipe block are skipped")
    func arrayAndOtherBlocks() throws {
        let json = """
        [{"@type":"BreadcrumbList","itemListElement":[]},
         {"@type":"http://schema.org/Recipe","name":"Cacık","recipeIngredient":"1 su bardağı yoğurt\\n1 adet salatalık",
          "recipeInstructions":["Salatalığı rendele.","Yoğurtla karıştır."]}]
        """
        let html = page(
            head: """
            <script>var x = {"@type":"Recipe"};</script>
            <script type="application/ld+json">{"@type":"Organization","name":"X"}</script>
            <script type="application/ld+json">\(json)</script>
            """
        )
        let data = try #require(RecipeJSONLDParser.parse(html: html))
        #expect(data.title == "Cacık")
        #expect(data.ingredientLines == ["1 su bardağı yoğurt", "1 adet salatalık"])
        #expect(data.steps.count == 2)
        #expect(data.servings == nil)
        #expect(data.totalMinutes == nil)
    }

    @Test("Recipe nested in mainEntity and raw line breaks inside strings")
    func nestedAndRawNewlines() throws {
        let json = "{\"@type\":\"WebPage\",\"mainEntity\":{\"@type\":\"Recipe\",\"name\":\"Ayran\",\"recipeYield\":2,"
            + "\"recipeIngredient\":[\"1 su bardağı yoğurt\"],\"recipeInstructions\":\"Çırp.\nServis et.\"}}"
        let data = try #require(RecipeJSONLDParser.parse(html: page(head: "<script type=\"application/ld+json\">\(json)</script>")))
        #expect(data.title == "Ayran")
        #expect(data.servings == 2)
        #expect(data.steps.count >= 1)
    }

    @Test("Pages without JSON-LD or with broken JSON give nil")
    func missing() {
        #expect(RecipeJSONLDParser.parse(html: page()) == nil)
        #expect(RecipeJSONLDParser.parse(html: page(head: "<script type=\"application/ld+json\">{not json</script>")) == nil)
        let noIngredients = "<script type=\"application/ld+json\">{\"@type\":\"Recipe\",\"name\":\"Boş\"}</script>"
        #expect(RecipeJSONLDParser.parse(html: page(head: noIngredients)) == nil)
    }

    @Test("Step numbering is stripped only when it is numbering")
    func stepNumbers() {
        #expect(RecipeJSONLDParser.strippingStepNumber("1. Soğanı doğra.") == "Soğanı doğra.")
        #expect(RecipeJSONLDParser.strippingStepNumber("2) Kavur.") == "Kavur.")
        #expect(RecipeJSONLDParser.strippingStepNumber("Adım 3: Pişir.") == "Pişir.")
        #expect(RecipeJSONLDParser.strippingStepNumber("1.5 litre su ekle.") == "1.5 litre su ekle.")
        #expect(RecipeJSONLDParser.strippingStepNumber("Stepte bekle.") == "Stepte bekle.")
    }

    @Test("makeRecipe parses ingredients, clamps values and guesses the category")
    func makeRecipe() throws {
        let data = try #require(RecipeJSONLDParser.parse(jsonLD: plainRecipeJSON))
        let recipe = data.makeRecipe(id: "custom-test")
        #expect(recipe.id == "custom-test")
        #expect(recipe.servings == 6)
        #expect(recipe.cookingTimeMinutes == 75)
        #expect(recipe.category == .atistirmalik)
        #expect(recipe.ingredients.map(\.name) == ["kırmızı mercimek", "ince bulgur", "tuz"]
            || recipe.ingredients.map(\.name) == ["kırmızı mercimek", "bulgur", "tuz"])
        #expect(recipe.ingredients.first?.unit == .suBardagi)
        #expect(recipe.steps.count == 3)

        let unknown = ImportedRecipeData(title: "X", servings: 500, totalMinutes: nil, ingredientLines: ["tuz"], steps: ["a"])
            .makeRecipe(id: "custom-x")
        #expect(unknown.servings == 20)
        #expect(unknown.cookingTimeMinutes == 30)
    }
}

@Suite("HTMLText")
struct HTMLTextTests {
    @Test("Entities")
    func entities() {
        #expect(HTMLText.decodeEntities("Tuz &amp; biber") == "Tuz & biber")
        #expect(HTMLText.decodeEntities("Ya&#287;") == "Yağ")
        #expect(HTMLText.decodeEntities("&#x131;") == "ı")
        #expect(HTMLText.decodeEntities("A &unknown; B") == "A &unknown; B")
        #expect(HTMLText.decodeEntities("5 & 6") == "5 & 6")
    }

    @Test("Tags become text with line breaks")
    func tags() {
        #expect(HTMLText.plainText("<p>Bir</p><p>İki <b>kalın</b></p>") == "Bir\nİki kalın")
        #expect(HTMLText.plainText("A<br/>B<br>C") == "A\nB\nC")
    }

    @Test("Page text puts meta descriptions first and drops scripts")
    func pageText() {
        let html = """
        <html><head><title>Insta</title>
        <meta property="og:description" content="Kekin tarifi: 3 yumurta, 1 su bardağı şeker">
        <script>alert(1)</script></head>
        <body><div>Görünen metin</div><script>var a = 1;</script><style>p{}</style></body></html>
        """
        let text = HTMLText.pageText(fromHTML: html, maxLength: 1000)
        #expect(text.hasPrefix("Insta\nKekin tarifi: 3 yumurta, 1 su bardağı şeker"))
        #expect(text.contains("Görünen metin"))
        #expect(!text.contains("alert"))
        #expect(!text.contains("var a"))
        #expect(HTMLText.pageText(fromHTML: html, maxLength: 5).count == 5)
    }

    @Test("Attributes with either quote style")
    func attributes() {
        #expect(HTMLText.attribute("content", in: " name='description' content='Merhaba dünya'") == "Merhaba dünya")
        #expect(HTMLText.attribute("name", in: " itemname=\"x\" name=\"y\"") == "y")
        #expect(HTMLText.attribute("content", in: " name=\"a\"") == nil)
    }
}

@Suite("RecipeImportInput")
struct RecipeImportInputTests {
    @Test("Links are detected and upgraded to https")
    func links() {
        #expect(RecipeImportInput.classify("https://www.nefisyemektarifleri.com/menemen/")
            == .url(URL(string: "https://www.nefisyemektarifleri.com/menemen/")!))
        #expect(RecipeImportInput.classify("  http://example.com/tarif  ") == .url(URL(string: "https://example.com/tarif")!))
        #expect(RecipeImportInput.classify("www.example.com/a") == .url(URL(string: "https://www.example.com/a")!))
        #expect(RecipeImportInput.classify("Bu tarife bayıldım! https://example.com/kek")
            == .url(URL(string: "https://example.com/kek")!))
    }

    @Test("Everything else is text; empty input is nil")
    func text() {
        #expect(RecipeImportInput.classify("   ") == nil)
        #expect(RecipeImportInput.classify("2 yumurta\n1 domates\nKarıştır ve pişir.") == .text("2 yumurta\n1 domates\nKarıştır ve pişir."))
        #expect(RecipeImportInput.classify("https://a.com https://b.com") == .text("https://a.com https://b.com"))
        #expect(RecipeImportInput.classify("ftp://example.com") == .text("ftp://example.com"))
        let long = String(repeating: "a", count: RecipeImportInput.maxTextLength + 50)
        if case let .text(value) = RecipeImportInput.classify(long + " b") {
            #expect(value.count == RecipeImportInput.maxTextLength)
        } else {
            Issue.record("Long input should be text")
        }
    }
}

@Suite("RecipeImportCategory")
struct RecipeImportCategoryTests {
    static let cases: [(String, [String], RecipeCategory)] = [
        ("Mercimek Çorbası", [], .corba),
        ("Makarna Salatası", [], .salata),
        ("Kahveli Kek", [], .tatli),
        ("Sigara Böreği", [], .atistirmalik),
        ("Menemen", [], .kahvalti),
        ("Fırında Tavuk", [], .anaYemek),
        ("Tavuk", ["Dessert"], .tatli),
        ("Ev Yapımı Limonata", [], .icecek)
    ]

    @Test("Hints win over the title; title keywords with suffixes match", arguments: RecipeImportCategoryTests.cases)
    func guess(title: String, hints: [String], expected: RecipeCategory) {
        #expect(RecipeImportCategory.guess(title: title, hints: hints) == expected)
    }
}
