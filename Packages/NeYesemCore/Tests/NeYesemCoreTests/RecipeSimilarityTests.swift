import Foundation
import Testing
@testable import NeYesemCore

private func dish(_ id: String, _ category: RecipeCategory, _ names: [String]) -> Recipe {
    Recipe(
        id: id, title: id, summary: "", category: category, cookingTimeMinutes: 20, difficulty: .easy,
        servings: 2, ingredients: names.map { RecipeIngredient(name: $0) },
        steps: [RecipeStep(instruction: "Pişir.")]
    )
}

@Suite("Recipe similarity")
struct RecipeSimilarityTests {
    private let menemen = dish("menemen", .kahvalti, ["yumurta", "domates", "biber", "tuz", "sıvı yağ"])
    private let sahanda = dish("sahanda", .kahvalti, ["yumurta", "tereyağı", "tuz"])
    private let domatesli = dish("domatesli-yumurta", .kahvalti, ["yumurta", "domates", "tuz"])
    private let corba = dish("mercimek", .corba, ["mercimek", "soğan", "havuç", "tuz"])

    @Test("Shared main ingredients make recipes similar; staples do not count")
    func shared() {
        let result = RecipeSimilarity.similar(to: menemen, in: [menemen, sahanda, domatesli, corba])
        // domatesli: 2 of 3 shared; sahanda: 1 of 3 (tereyağı is a staple); soup: none.
        #expect(result.map(\.id) == ["domatesli-yumurta", "sahanda"])
    }

    @Test("A recipe is never similar to itself and the limit holds")
    func selfAndLimit() {
        let many = (0..<10).map { dish("m\($0)", .kahvalti, ["yumurta", "domates", "biber"]) }
        let result = RecipeSimilarity.similar(to: menemen, in: [menemen] + many, limit: 3)
        #expect(result.count == 3)
        #expect(!result.contains { $0.id == "menemen" })
    }

    @Test("Only staples: nothing to compare")
    func onlyStaples() {
        let plain = dish("tuzlu-su", .icecek, ["su", "tuz"])
        #expect(RecipeSimilarity.similar(to: plain, in: [menemen, sahanda]).isEmpty)
    }
}
