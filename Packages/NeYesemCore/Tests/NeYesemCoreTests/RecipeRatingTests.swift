import Foundation
import Testing
@testable import NeYesemCore

@Suite("Recipe ratings")
struct RecipeRatingTests {
    private func recipes() throws -> [Recipe] {
        Array(try RecipeCatalog.loadBundled().prefix(4))
    }

    private func entry(_ recipe: Recipe, _ secondsAgo: TimeInterval) -> CookLogEntry {
        CookLogEntry(recipe: recipe, cookedAt: Date(timeIntervalSince1970: 1_000_000 - secondsAgo))
    }

    @Test("Only liked recipes are listed, most cooked first")
    func mostCookedFirst() throws {
        let all = try recipes()
        let ratings: [String: RecipeRating] = [all[0].id: .liked, all[1].id: .liked, all[2].id: .disliked]
        let log = [entry(all[0], 10), entry(all[1], 20), entry(all[1], 30), entry(all[2], 5)]
        let ranked = RecipeRatingRanking.mostLiked(ratings: ratings, cookLog: log, recipes: all)
        #expect(ranked.map(\.id) == [all[1].id, all[0].id])
    }

    @Test("Ties go to the most recently cooked")
    func recentBreaksTies() throws {
        let all = try recipes()
        let ratings: [String: RecipeRating] = [all[0].id: .liked, all[1].id: .liked]
        let log = [entry(all[0], 100), entry(all[1], 10)]
        let ranked = RecipeRatingRanking.mostLiked(ratings: ratings, cookLog: log, recipes: all)
        #expect(ranked.map(\.id) == [all[1].id, all[0].id])
    }

    @Test("Limit and duplicate ids are respected")
    func limitAndDuplicates() throws {
        let all = try recipes()
        let ratings = Dictionary(uniqueKeysWithValues: all.map { ($0.id, RecipeRating.liked) })
        let ranked = RecipeRatingRanking.mostLiked(ratings: ratings, cookLog: [], recipes: all + all, limit: 3)
        #expect(ranked.count == 3)
        #expect(Set(ranked.map(\.id)).count == 3)
        #expect(RecipeRatingRanking.mostLiked(ratings: [:], cookLog: [], recipes: all).isEmpty)
    }

    @Test("Storage round-trips and drops unknown values")
    func storageRoundTrip() throws {
        let ratings: [String: RecipeRating] = ["a": .liked, "b": .disliked]
        #expect(RecipeRatingStorage.decode(RecipeRatingStorage.encode(ratings)) == ratings)
        let junk = try JSONEncoder().encode(["a": "liked", "c": "meh"])
        #expect(RecipeRatingStorage.decode(junk) == ["a": .liked])
        #expect(RecipeRatingStorage.decode(nil).isEmpty)
    }
}
