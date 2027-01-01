import Foundation
import NeYesemCore

/// Estimates a cooked dish from one photo: name, portion, nutrition, confidence and tips.
@MainActor
protocol DishAnalysisAI: AnyObject {
    /// `jpeg` is already downscaled by the caller (`ImageCompressor`).
    func analyzeDish(jpeg: Data) async throws -> DishAnalysis
}

enum DishAnalysisPrompts {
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
        let key = visionKey(.dishAnalysis, [jpeg])
        if case let .dish(analysis)? = previousVision(key) { return analysis }
        let access = try await checkAccess(.dishAnalysis)
        guard let analyzer = service as? any DishAnalysisAI else { throw .notConfigured }
        let analysis: DishAnalysis
        do {
            analysis = try await analyzer.analyzeDish(jpeg: jpeg)
        } catch let error as AIServiceError {
            throw error
        } catch {
            throw .unavailable
        }
        try confirmAccess(access)
        rememberVision(.dish(analysis), key: key)
        gate.recordUse(.dishAnalysis)
        return analysis
    }
}
