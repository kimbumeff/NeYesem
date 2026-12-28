import Foundation
import NeYesemCore

/// Last AI failure in a form testers can read back to us; shown small under AI error messages.
@MainActor
enum AIDiagnostics {
    static var lastFailure: String?
}

// MARK: - Prompts

enum GeminiPrompts {
    static func visionRequest(imageCount: Int) -> String {
        "Bu \(imageCount) fotoğraftaki gıda ürünlerini listele."
    }

    /// Compact context only (AI_SPEC §10): no names, emails or ids.
    static func chefRequest(_ request: ChefRequest, maxIngredients: Int) -> String {
        let context = ChefPromptContext(
            ingredients: Array(request.ingredients.prefix(maxIngredients)),
            allergies: request.allergies.map(\.displayName).sorted(),
            dislikedIngredients: Array(request.dislikedIngredients.prefix(maxIngredients)),
            dietaryTags: request.dietaryTags.map(\.displayName).sorted(),
            maxMinutes: request.maxMinutes,
            servings: request.servings,
            onlyWhatIHave: request.onlyWhatIHave,
            note: request.note,
            useSoon: request.useSoon,
            leftovers: request.leftovers,
            seasonalProduce: request.seasonalProduce,
            budgetFriendly: request.budgetFriendly,
            forKids: request.forKids,
            region: request.region?.displayName,
            tasteHints: request.tasteSummary
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let json = (try? encoder.encode(context)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        return "Bu bilgilere göre tek bir tarif oluştur:\n\(json)"
    }
}

private struct ChefPromptContext: Encodable {
    let ingredients: [String]
    let allergies: [String]
    let dislikedIngredients: [String]
    let dietaryTags: [String]
    let maxMinutes: Int?
    let servings: Int
    let onlyWhatIHave: Bool
    let note: String
    let useSoon: [String]
    let leftovers: [String]
    let seasonalProduce: [String]
    let budgetFriendly: Bool
    let forKids: Bool
    let region: String?
    let tasteHints: String
}
