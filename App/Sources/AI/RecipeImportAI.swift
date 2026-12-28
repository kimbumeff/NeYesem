import Foundation
import NeYesemCore

/// Turns pasted recipe text (or the readable text of a web page without structured data) into
/// the app's recipe structure. Used only when the deterministic JSON-LD reader found nothing.
@MainActor
protocol RecipeImportAI: AnyObject {
    /// `text` is already length-limited (`RecipeImportInput.maxTextLength`).
    func importRecipe(fromText text: String, sourceURL: URL?) async throws -> Recipe
}

enum RecipeImportPrompts {
    static func request(text: String, sourceURL: URL?) -> String {
        let source = sourceURL?.host.map { "Kaynak site: \($0)\n" } ?? ""
        return "\(source)Aşağıdaki metni tarife dönüştür:\n<<<\n\(text)\n>>>"
    }
}

// MARK: - Mock

extension MockAIService: RecipeImportAI {
    static let importedRecipeTitle = "Ev Usulü Mercimek Çorbası"

    func importRecipe(fromText text: String, sourceURL: URL?) async throws -> Recipe {
        try await Task.sleep(nanoseconds: Self.responseDelayNanoseconds)
        return Recipe(
            id: "ai-mock-import-mercimek",
            title: Self.importedRecipeTitle,
            summary: "Yapıştırdığın nottan derlenen, limonla servis edilen klasik çorba.",
            category: .corba,
            cookingTimeMinutes: 35,
            difficulty: .easy,
            servings: 4,
            dietaryTags: [.vegan],
            ingredients: [
                RecipeIngredient(name: "kırmızı mercimek", quantity: 1, unit: .suBardagi),
                RecipeIngredient(name: "soğan", quantity: 1, unit: .adet),
                RecipeIngredient(name: "havuç", quantity: 1, unit: .adet),
                RecipeIngredient(name: "zeytinyağı", quantity: 2, unit: .yemekKasigi),
                RecipeIngredient(name: "su", quantity: 6, unit: .suBardagi),
                RecipeIngredient(name: "tuz", quantity: 1, unit: .tatliKasigi)
            ],
            steps: [
                RecipeStep(instruction: "Mercimeği bol suda, su berraklaşana kadar yıka."),
                RecipeStep(instruction: "Soğanı ve havucu küçük doğra, zeytinyağında orta ateşte 5 dakika kavur.", timerSeconds: 300),
                RecipeStep(instruction: "Mercimeği ve sıcak suyu ekle, kaynayınca ateşi kıs."),
                RecipeStep(instruction: "Mercimekler dağılana kadar kısık ateşte 25 dakika pişir.", timerSeconds: 1500),
                RecipeStep(instruction: "Tuzunu ekle, blenderdan geçir ve limonla servis et.")
            ],
            isAiGenerated: true
        )
    }
}

// MARK: - Client

extension AIClient {
    /// Quota, sign-in and provider errors are mapped like the other AI calls. Allergens are not
    /// filtered here: the user brings their own recipe, so the preview warns instead of hiding it.
    func importRecipe(fromText text: String, sourceURL: URL?) async throws(AIServiceError) -> Recipe {
        let access = try await checkAccess(.recipeImport)
        guard let importer = service as? any RecipeImportAI else { throw .notConfigured }
        let recipe: Recipe
        do {
            recipe = try await importer.importRecipe(fromText: text, sourceURL: sourceURL)
        } catch let error as AIServiceError {
            throw error
        } catch {
            throw .unavailable
        }
        try confirmAccess(access)
        gate.recordUse(.recipeImport)
        return recipe
    }
}
