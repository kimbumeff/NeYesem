import FirebaseAILogic
import Foundation
import NeYesemCore
import os

/// Estimates a cooked dish from one photo: name, portion, nutrition, confidence and tips.
@MainActor
protocol DishAnalysisAI: AnyObject {
    /// `jpeg` is already downscaled by the caller (`ImageCompressor`).
    func analyzeDish(jpeg: Data) async throws -> DishAnalysis
}

// MARK: - Gemini

extension GeminiAIService: DishAnalysisAI {
    func analyzeDish(jpeg: Data) async throws -> DishAnalysis {
        let model = ai.generativeModel(
            modelName: config.visionModel,
            generationConfig: GenerationConfig(responseMIMEType: "application/json", responseSchema: DishAnalysisSchemas.dish),
            systemInstruction: ModelContent(role: "system", parts: DishAnalysisPrompts.instruction),
            requestOptions: RequestOptions(timeout: Self.requestTimeout)
        )
        let parts: [any Part] = [
            InlineDataPart(data: jpeg, mimeType: "image/jpeg"),
            TextPart(DishAnalysisPrompts.request)
        ]
        let answer = try await generate(model: model, content: [ModelContent(role: "user", parts: parts)], feature: .dishAnalysis)
        do {
            return try DishAnalysisParser.parse(answer)
        } catch {
            logger.error("Dish analysis answer unusable: \(String(describing: error), privacy: .public)")
            throw AIServiceError.nothingFound
        }
    }
}

/// Deliberately loose (see `GeminiSchemas`): no enums, bounds or maxItems.
enum DishAnalysisSchemas {
    static let dish: Schema = .object(
        properties: [
            "dishName": .string(description: "Yemeğin Türkçe adı (ör. \"Mercimek Çorbası\"). Fotoğrafta pişmiş yemek yoksa boş metin."),
            "portion": .string(description: "Görünen porsiyonun Türkçe tarifi, ör. \"1 kase (yaklaşık 300 g)\"."),
            "estimatedGrams": .double(description: "Görünen porsiyonun tahmini gramı; bilinmiyorsa null.", nullable: true),
            "kcal": .double(description: "Görünen porsiyonun tahmini kalorisi (kcal)."),
            "protein": .double(description: "Protein, gram."),
            "carbs": .double(description: "Karbonhidrat, gram."),
            "fat": .double(description: "Yağ, gram."),
            "fiber": .double(description: "Lif, gram."),
            "confidence": .double(description: "0 ile 1 arası güven; yemek ya da porsiyon belirsizse düşük."),
            "tips": .array(items: .string(), description: "En fazla 3 kısa, nazik Türkçe öneri; tıbbi iddia yok."),
            "mainIngredients": .array(items: .string(), description: "Görünen ana malzemeler, küçük harf Türkçe adlar.")
        ],
        propertyOrdering: [
            "dishName", "portion", "estimatedGrams", "kcal", "protein", "carbs", "fat", "fiber",
            "confidence", "tips", "mainIngredients"
        ]
    )
}

enum DishAnalysisPrompts {
    static let instruction = """
    You estimate the nutrition of a cooked dish from a single photo for Ne Yesem?, a Turkish \
    cooking app. Identify the dish (prefer the common Turkish name), estimate the visible portion \
    and its calories, protein, carbohydrates, fat and fiber. Return only JSON matching the schema.
    Rules:
    - Write dishName, portion, tips and mainIngredients in Turkish.
    - Values describe the portion that is visible on the plate, not 100 g.
    - Be honest about uncertainty: lower the confidence for mixed plates, sauces, hidden oil or unclear portions.
    - Tips are short, friendly and practical (e.g. adding vegetables, less oil); never medical or diet advice.
    - If the photo shows no cooked food or drink, return an empty dishName and zeros.
    """

    static let request = "Bu tabaktaki yemeği tahmin et."
}

// MARK: - Mock

extension MockAIService: DishAnalysisAI {
    static let analyzedDishName = "Menemen"

    func analyzeDish(jpeg: Data) async throws -> DishAnalysis {
        try await Task.sleep(nanoseconds: Self.responseDelayNanoseconds)
        return DishAnalysis(
            dishName: Self.analyzedDishName,
            portion: "1 porsiyon (yaklaşık 250 g)",
            estimatedGrams: 250,
            nutrition: Nutrition(kcal: 310, protein: 15, carbs: 11, fat: 23, fiber: 2.5),
            confidence: 0.84,
            tips: [
                "Yanına tam buğday ekmeği ve yeşillik koyarsan lif artar.",
                "Yağı bir kaşık azaltmak yaklaşık 90 kcal eder."
            ],
            mainIngredients: ["yumurta", "domates", "sivri biber"]
        )
    }
}

// MARK: - Client

extension AIClient {
    func analyzeDish(jpeg: Data) async throws(AIServiceError) -> DishAnalysis {
        try await checkAccess(.dishAnalysis)
        guard let analyzer = service as? any DishAnalysisAI else { throw .notConfigured }
        let analysis: DishAnalysis
        do {
            analysis = try await analyzer.analyzeDish(jpeg: jpeg)
        } catch let error as AIServiceError {
            throw error
        } catch {
            throw .unavailable
        }
        gate.recordUse(.dishAnalysis)
        return analysis
    }
}
