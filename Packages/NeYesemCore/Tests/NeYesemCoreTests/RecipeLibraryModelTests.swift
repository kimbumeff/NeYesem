import Foundation
import Testing
@testable import NeYesemCore

private let libraryDate = Date(timeIntervalSince1970: 1_800_000_000)
private let laterLibraryDate = libraryDate.addingTimeInterval(600)

private func customRecipe(_ id: String = "custom-1", title: String = "Annemin Pilavı") -> Recipe {
    Recipe(
        id: id, title: title, summary: "", category: .anaYemek, cookingTimeMinutes: 25,
        difficulty: .easy, servings: 2, ingredients: [RecipeIngredient(name: "pirinç")],
        steps: [RecipeStep(instruction: "Pişir.")]
    )
}

private func snapshotWithCollection(_ name: String = "Hafta içi") throws -> (RecipeLibrarySnapshot, RecipeCollection) {
    let result = try #require(RecipeLibrarySnapshot.empty.addingCollection(name: name, emoji: "🍲", at: libraryDate))
    return (result.snapshot, result.collection)
}

@Suite("RecipeLibrary collections")
struct RecipeLibraryCollectionTests {
    @Test("Adding a collection trims the name and keeps the first emoji")
    func addCollection() throws {
        let result = try #require(RecipeLibrarySnapshot.empty.addingCollection(name: "  Misafir  ", emoji: "🎉🎂", at: libraryDate))
        #expect(result.collection.name == "Misafir")
        #expect(result.collection.emoji == "🎉")
        #expect(result.snapshot.collections == [result.collection])
    }

    @Test("Empty, duplicate and reserved names are rejected")
    func rejectsInvalidNames() throws {
        let (snapshot, _) = try snapshotWithCollection("Hafta içi")
        #expect(snapshot.addingCollection(name: "   ", emoji: "", at: libraryDate) == nil)
        #expect(snapshot.addingCollection(name: "HAFTA İÇİ", emoji: "", at: libraryDate) == nil)
        #expect(snapshot.addingCollection(name: "favoriler", emoji: "", at: libraryDate) == nil)
    }

    @Test("Blank emoji falls back to the default and long names are capped")
    func defaultsAndCaps() throws {
        let long = String(repeating: "a", count: 60)
        let result = try #require(RecipeLibrarySnapshot.empty.addingCollection(name: long, emoji: " ", at: libraryDate))
        #expect(result.collection.emoji == RecipeCollection.defaultEmoji)
        #expect(result.collection.name.count == RecipeCollection.maxNameLength)
    }

    @Test("Recipes are added once, in order, and can be toggled out")
    func membership() throws {
        let (snapshot, collection) = try snapshotWithCollection()
        let updated = snapshot
            .adding(recipeId: "menemen", toCollection: collection.id)
            .adding(recipeId: "pilav", toCollection: collection.id)
            .adding(recipeId: "menemen", toCollection: collection.id)
        #expect(updated.collection(id: collection.id)?.recipeIds == ["menemen", "pilav"])
        #expect(updated.collections(containing: "pilav").map(\.id) == [collection.id])

        let toggled = updated.togglingMembership(recipeId: "menemen", collection: collection.id)
        #expect(toggled.collection(id: collection.id)?.recipeIds == ["pilav"])
        let back = toggled.togglingMembership(recipeId: "menemen", collection: collection.id)
        #expect(back.collection(id: collection.id)?.recipeIds == ["pilav", "menemen"])
        #expect(snapshot.collection(id: collection.id)?.recipeIds == [], "Original snapshot must not change")
    }

    @Test("Rename keeps recipes; invalid or taken names leave it unchanged")
    func rename() throws {
        let (first, collection) = try snapshotWithCollection("Hafta içi")
        let second = try #require(first.addingCollection(name: "Tatlılar", emoji: "🍰", at: libraryDate)).snapshot
        let withRecipe = second.adding(recipeId: "menemen", toCollection: collection.id)

        let renamed = withRecipe.renamingCollection(id: collection.id, to: " Akşam ", emoji: "🌙")
        #expect(renamed.collection(id: collection.id)?.name == "Akşam")
        #expect(renamed.collection(id: collection.id)?.emoji == "🌙")
        #expect(renamed.collection(id: collection.id)?.recipeIds == ["menemen"])

        #expect(withRecipe.renamingCollection(id: collection.id, to: "tatlılar") == withRecipe)
        #expect(withRecipe.renamingCollection(id: collection.id, to: "") == withRecipe)
        // Renaming to its own name (different case) is allowed.
        #expect(withRecipe.renamingCollection(id: collection.id, to: "HAFTA İÇİ").collection(id: collection.id)?.name == "HAFTA İÇİ")
    }

    @Test("Removing a collection drops only that collection")
    func removeCollection() throws {
        let (first, collection) = try snapshotWithCollection("Hafta içi")
        let second = try #require(first.addingCollection(name: "Tatlılar", emoji: "🍰", at: libraryDate))
        let removed = second.snapshot.removingCollection(id: collection.id)
        #expect(removed.collections.map(\.id) == [second.collection.id])
    }
}

@Suite("RecipeLibrary notes")
struct RecipeLibraryNoteTests {
    @Test("Notes are trimmed, capped and rated 1–5")
    func cleaning() {
        let snapshot = RecipeLibrarySnapshot.empty
            .settingNote(text: "  Az tuz koy.\n", rating: 4, for: "menemen", at: libraryDate)
        #expect(snapshot.note(for: "menemen") == RecipeNote(text: "Az tuz koy.", rating: 4, updatedAt: libraryDate))

        let long = String(repeating: "x", count: RecipeNote.maxLength + 50)
        let capped = RecipeLibrarySnapshot.empty.settingNote(text: long, rating: 9, for: "a", at: libraryDate)
        #expect(capped.note(for: "a")?.text.count == RecipeNote.maxLength)
        #expect(capped.note(for: "a")?.rating == nil)
    }

    @Test("An empty note without rating deletes the note")
    func deletes() {
        let snapshot = RecipeLibrarySnapshot.empty
            .settingNote(text: "Güzel", rating: nil, for: "menemen", at: libraryDate)
            .settingNote(text: "   ", rating: nil, for: "menemen", at: laterLibraryDate)
        #expect(snapshot.note(for: "menemen") == nil)

        let ratingOnly = RecipeLibrarySnapshot.empty.settingNote(text: "", rating: 5, for: "menemen", at: libraryDate)
        #expect(ratingOnly.note(for: "menemen")?.rating == 5)
    }
}

@Suite("RecipeLibrary custom recipes")
struct RecipeLibraryCustomRecipeTests {
    @Test("Upsert inserts once and replaces in place; non-custom ids are ignored")
    func upsert() {
        let snapshot = RecipeLibrarySnapshot.empty
            .upsertingCustomRecipe(customRecipe("custom-1"))
            .upsertingCustomRecipe(customRecipe("custom-2", title: "Kek"))
            .upsertingCustomRecipe(customRecipe("custom-1", title: "Yeni Pilav"))
            .upsertingCustomRecipe(customRecipe("menemen"))
        #expect(snapshot.customRecipes.map(\.id) == ["custom-1", "custom-2"])
        #expect(snapshot.customRecipe(id: "custom-1")?.title == "Yeni Pilav")
    }

    @Test("Removing a custom recipe also removes its note and collection memberships")
    func removeCascades() throws {
        let (base, collection) = try snapshotWithCollection()
        let snapshot = base
            .upsertingCustomRecipe(customRecipe("custom-1"))
            .adding(recipeId: "custom-1", toCollection: collection.id)
            .adding(recipeId: "menemen", toCollection: collection.id)
            .settingNote(text: "Not", rating: 3, for: "custom-1", at: libraryDate)
            .removingCustomRecipe(id: "custom-1")
        #expect(snapshot.customRecipes.isEmpty)
        #expect(snapshot.note(for: "custom-1") == nil)
        #expect(snapshot.collection(id: collection.id)?.recipeIds == ["menemen"])
    }

    @Test("Generated ids carry the custom prefix")
    func ids() {
        let id = RecipeLibrarySnapshot.makeCustomRecipeId()
        #expect(RecipeLibrarySnapshot.isCustomRecipeId(id))
        #expect(!RecipeLibrarySnapshot.isCustomRecipeId("menemen"))
    }
}

@Suite("RecipeLibrary persistence")
struct RecipeLibraryCodingTests {
    @Test("Snapshot survives a JSON round trip")
    func roundTrip() throws {
        let (base, collection) = try snapshotWithCollection()
        let snapshot = base
            .adding(recipeId: "menemen", toCollection: collection.id)
            .settingNote(text: "Not", rating: 2, for: "menemen", at: libraryDate)
            .upsertingCustomRecipe(customRecipe())
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(RecipeLibrarySnapshot.self, from: encoder.encode(snapshot))
        #expect(decoded == snapshot)
    }

    @Test("Broken entries are dropped instead of failing the library")
    func tolerant() throws {
        let json = """
        {
          "collections": [
            {"id": "6F9619FF-8B86-D011-B42D-00C04FC964FF", "name": "İyi"},
            {"name": "Kimliksiz"}
          ],
          "notes": {"menemen": {"text": "Harika", "rating": 7}, "bozuk": 42},
          "customRecipes": [{"id": "custom-x"}],
          "future": true
        }
        """
        let decoded = try JSONDecoder().decode(RecipeLibrarySnapshot.self, from: Data(json.utf8))
        #expect(decoded.collections.map(\.name) == ["İyi"])
        #expect(decoded.collections.first?.emoji == RecipeCollection.defaultEmoji)
        #expect(decoded.notes["menemen"]?.text == "Harika")
        #expect(decoded.notes["menemen"]?.rating == nil)
        #expect(decoded.notes["bozuk"] == nil)
        #expect(decoded.customRecipes.isEmpty)
        #expect(decoded.version == RecipeLibrarySnapshot.currentVersion)
    }

    @Test("An empty object decodes to an empty library")
    func emptyObject() throws {
        let decoded = try JSONDecoder().decode(RecipeLibrarySnapshot.self, from: Data("{}".utf8))
        #expect(decoded == .empty)
    }
}

@Suite("Custom recipe drafts")
struct CustomRecipeDraftTests {
    private func validDraft() -> CustomRecipeDraft {
        CustomRecipeDraft(
            title: "  Fırın Makarna ",
            summary: "Pazar klasiği",
            category: .makarna,
            cookingTimeMinutes: 40,
            servings: 4,
            difficulty: .medium,
            ingredients: [
                .init(name: "Makarna", amount: "500", unit: .gram),
                .init(name: "Süt", amount: "1,5", unit: .suBardagi),
                .init(name: "Tuz"),
                .init(name: "   ")
            ],
            steps: [
                .init(instruction: "Makarnayı haşla.", timerMinutes: 8),
                .init(instruction: ""),
                .init(instruction: "Fırına ver.", timerMinutes: 0)
            ]
        )
    }

    @Test("A valid draft becomes a custom recipe; blank rows are skipped")
    func makesRecipe() throws {
        let recipe = try #require(validDraft().makeRecipe(newId: "custom-abc"))
        #expect(recipe.id == "custom-abc")
        #expect(recipe.title == "Fırın Makarna")
        #expect(recipe.category == .makarna)
        #expect(recipe.servings == 4)
        #expect(recipe.ingredients.count == 3)
        #expect(recipe.ingredients[1].quantity == 1.5)
        #expect(recipe.ingredients[1].unit == .suBardagi)
        #expect(recipe.ingredients[2].quantity == nil)
        #expect(recipe.ingredients[2].unit == nil)
        #expect(recipe.steps.map(\.timerSeconds) == [480, nil])
        #expect(!recipe.isAiGenerated)
    }

    @Test("A non-prefixed id is given the custom prefix")
    func prefixesIds() throws {
        let recipe = try #require(validDraft().makeRecipe(newId: "abc"))
        #expect(recipe.id == "custom-abc")
    }

    @Test("Missing title, ingredients, steps and bad numbers are reported")
    func issues() {
        let draft = CustomRecipeDraft(
            title: " ",
            cookingTimeMinutes: 0,
            servings: 30,
            ingredients: [.init(name: "Un", amount: "bir")],
            steps: [.init(instruction: "  ")]
        )
        #expect(draft.issues == [.missingTitle, .invalidTime, .invalidServings, .noSteps, .invalidAmount(ingredient: "Un")])
        #expect(draft.makeRecipe() == nil)
        #expect(CustomRecipeDraft().issues.contains(.noIngredients))
    }

    @Test("Editing round-trips through a draft and keeps the id")
    func editRoundTrip() throws {
        let original = try #require(validDraft().makeRecipe(newId: "custom-abc"))
        let draft = CustomRecipeDraft(recipe: original)
        #expect(draft.recipeId == "custom-abc")
        #expect(draft.ingredients[1].amount == "1,5")
        #expect(draft.steps.first?.timerMinutes == 8)
        let again = try #require(draft.makeRecipe(newId: "custom-other"))
        #expect(again == original)
    }

    @Test("Amounts accept comma or dot decimals and reject non-positive values")
    func amounts() {
        #expect(CustomRecipeDraft.parseAmount("1,5") == 1.5)
        #expect(CustomRecipeDraft.parseAmount(" 2 ") == 2)
        #expect(CustomRecipeDraft.parseAmount("0") == nil)
        #expect(CustomRecipeDraft.parseAmount("") == nil)
    }
}
