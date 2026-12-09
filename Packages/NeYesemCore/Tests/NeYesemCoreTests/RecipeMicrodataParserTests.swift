import Testing
@testable import NeYesemCore

@Suite("Recipe microdata")
struct RecipeMicrodataParserTests {
    private let page = """
    <html><body>
    <div itemscope itemtype="https://schema.org/Recipe">
      <h1 itemprop="name">Fırında Karnıyarık</h1>
      <p itemprop="description">Patlıcan &amp; kıyma, fırında.</p>
      <meta itemprop="totalTime" content="PT1H10M">
      <span itemprop="recipeYield">4 kişilik</span>
      <ul>
        <li itemprop="recipeIngredient">4 adet patlıcan</li>
        <li itemprop="recipeIngredient">250 g <b>kıyma</b></li>
        <li itemprop="recipeIngredient">1 adet soğan</li>
      </ul>
      <ol itemprop="recipeInstructions">
        <li>1. Patlıcanları alacalı soy ve kızart.</li>
        <li>2. Kıymayı soğanla kavur.</li>
        <li>3. Doldurup 30 dakika fırınla.</li>
      </ol>
      <meta itemprop="recipeCategory" content="Ana Yemek">
    </div>
    </body></html>
    """

    @Test("A microdata recipe is read: title, amounts, steps, time, servings")
    func parsesMicrodata() throws {
        let recipe = try #require(RecipeMicrodataParser.parse(html: page))
        #expect(recipe.title == "Fırında Karnıyarık")
        #expect(recipe.summary == "Patlıcan & kıyma, fırında.")
        #expect(recipe.ingredientLines == ["4 adet patlıcan", "250 g kıyma", "1 adet soğan"])
        #expect(recipe.steps == ["Patlıcanları alacalı soy ve kızart.", "Kıymayı soğanla kavur.", "Doldurup 30 dakika fırınla."])
        #expect(recipe.totalMinutes == 70)
        #expect(recipe.servings == 4)
        #expect(recipe.categoryHints.contains("Ana Yemek"))
    }

    @Test("The page parser falls back to microdata when there is no JSON-LD")
    func fallback() {
        #expect(RecipeJSONLDParser.parse(html: page)?.title == "Fırında Karnıyarık")
    }

    @Test("Pages without a recipe type or without ingredients give nil")
    func notARecipe() {
        #expect(RecipeMicrodataParser.parse(html: "<h1 itemprop=\"name\">Merhaba</h1>") == nil)
        let noIngredients = "<div itemtype=\"http://schema.org/Recipe\"><h1 itemprop=\"name\">Boş</h1></div>"
        #expect(RecipeMicrodataParser.parse(html: noIngredients) == nil)
    }
}
