import Foundation
import FirebaseAuth
import FirebaseFunctions
import NeYesemCore

/// Only the callable receives the Firebase credentials. The provider key stays on the server.
@MainActor
final class KitchenAssistant: AIService, ReceiptAI, DishAnalysisAI, RecipeImportAI, MealPlanAI, ChefChatAI {
    struct Request: Encodable, Sendable {
        let feature: String
        let text: String
        let images: [String]
        let language: String
        let consent: String
        let expectedUID: String
        let requestID: String
        let allergens: [String]
    }
    struct Reply: Decodable, Sendable {
        let result: String
    }

    var isAvailable: Bool { true }

    private func answer(_ feature: AIFeature, text: String, images: [Data] = [], allergies: Set<Allergen> = []) async throws -> String {
        guard let user = Auth.auth().currentUser else { throw AIServiceError.signInRequired }
        let revisionKey = AIClient.consentKey + ".revision"
        let revision = UserDefaults.standard.string(forKey: revisionKey)
        let token = try await user.getIDTokenResult()
        guard token.claims["adultVerified"] as? Bool == true else { throw AIServiceError.adultVerificationRequired }
        guard !Task.isCancelled, Auth.auth().currentUser?.uid == user.uid,
              UserDefaults.standard.string(forKey: revisionKey) == revision,
              UserDefaults.standard.string(forKey: AIClient.consentKey) == user.uid else {
            throw AIServiceError.sharingPermissionRequired
        }
        let callable = Functions.functions().httpsCallable(
            "kitchenAssistant", requestAs: Request.self, responseAs: Reply.self
        )
        let payload = Request(feature: feature.rawValue, text: text,
                              images: images.map { $0.base64EncodedString() },
                              language: ContentLocale.current.rawValue, consent: "openai-v1", expectedUID: user.uid, requestID: UUID().uuidString,
                              allergens: allergies.map(\.rawValue).sorted())
        do {
            let response = try await callable(payload)
            guard !Task.isCancelled, Auth.auth().currentUser?.uid == user.uid,
                  UserDefaults.standard.string(forKey: revisionKey) == revision,
                  UserDefaults.standard.string(forKey: AIClient.consentKey) == user.uid else {
                throw AIServiceError.sharingPermissionRequired
            }
            return response.result
        } catch let error as NSError where error.domain == FunctionsErrorDomain &&
            error.code == FunctionsErrorCode.failedPrecondition.rawValue &&
            (error.userInfo[FunctionsErrorDetailsKey] as? [String: String])?["reason"] == "food_safety" {
            throw AIServiceError.foodSafety
        } catch let error as NSError where error.domain == FunctionsErrorDomain &&
            error.code == FunctionsErrorCode.resourceExhausted.rawValue &&
            (error.userInfo[FunctionsErrorDetailsKey] as? [String: String])?["reason"] == "monthly_quota" {
            throw AIServiceError.quotaExceeded(feature)
        }
    }

    func scan(images: [Data]) async throws -> [ScannedItem] {
        let photos = Array(images.prefix(ImageCompressor.maxImages))
        guard !photos.isEmpty else { throw AIServiceError.nothingFound }
        let text = try await answer(.photoScan, text: GeminiPrompts.visionRequest(imageCount: photos.count), images: photos)
        return try AIResponseParser.parseScan(text)
    }

    func scanReceipt(images: [Data]) async throws -> [ScannedItem] {
        let photos = Array(images.prefix(ImageCompressor.maxImages))
        guard !photos.isEmpty else { throw AIServiceError.nothingFound }
        let text = try await answer(.receiptScan, text: ReceiptPrompts.request(imageCount: photos.count), images: photos)
        return try AIResponseParser.parseScan(text)
    }

    func chefRecipe(for request: ChefRequest) async throws -> Recipe {
        let prompt = GeminiPrompts.chefRequest(request, maxIngredients: 60)
        let text = try await answer(.chef, text: prompt, allergies: request.allergies)
        let parsed = try AIResponseParser.parseChef(text, pantry: request.ingredients + request.leftovers)
        return parsed.recipe
    }

    func importRecipe(fromText text: String, sourceURL: URL?) async throws -> Recipe {
        let output = try await answer(.recipeImport, text: RecipeImportPrompts.request(text: text, sourceURL: nil))
        return try AIResponseParser.parseRecipe(output)
    }

    func analyzeDish(jpeg: Data) async throws -> DishAnalysis {
        let text = try await answer(.dishAnalysis, text: DishAnalysisPrompts.request, images: [jpeg])
        return try DishAnalysisParser.parse(text)
    }

    func refineMealPlan(_ request: MealPlanAIRequest) async throws -> MealPlanAIResponse {
        let text = try await answer(.mealPlan, text: MealPlanGemini.prompt(request))
        return try MealPlanRefinement.parse(text)
    }

    func chefChatReply(history: [ChefChatMessage], context: ChefChatContext) async throws -> String {
        let turns = ChefChatPrompts.trimmedHistory(history)
        guard turns.last?.role == .user else { throw AIServiceError.unavailable }
        let lines = turns.map { ($0.role == .user ? "User: " : "Chef: ") + $0.text }
        let input = ([ChefChatPrompts.instruction(for: context)] + lines).joined(separator: "\n")
        let questions = history.filter { $0.role == .user }.map(\.text)
        let avoided = FoodReplyGuard.restrictions(context.allergies, questions: questions)
        let text = try await answer(.chefChat, text: input, allergies: avoided)
        return ChefChatPrompts.cleanedReply(text)
    }
}
