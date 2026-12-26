import FirebaseAILogic
import Foundation
import NeYesemCore
import os

/// Optional AI touch on a weekly plan: the model may only reorder / swap recipes by id from the
/// candidate list it is given and add one line of reasoning per day. Everything it returns is
/// validated by `MealPlanRefinement`; on any failure the caller keeps the deterministic plan.
@MainActor
protocol MealPlanAI: AnyObject {
    func refineMealPlan(_ request: MealPlanAIRequest) async throws -> MealPlanAIResponse
}

// MARK: - Gemini

extension GeminiAIService: MealPlanAI {
    func refineMealPlan(_ request: MealPlanAIRequest) async throws -> MealPlanAIResponse {
        let model = ai.generativeModel(
            modelName: config.chefModel,
            generationConfig: GenerationConfig(responseMIMEType: "application/json", responseSchema: MealPlanGemini.schema),
            systemInstruction: ModelContent(role: "system", parts: MealPlanGemini.instruction + AIOutputLanguage.mealPlanRule),
            requestOptions: RequestOptions(timeout: Self.requestTimeout)
        )
        let parts: [any Part] = [TextPart(MealPlanGemini.prompt(request))]
        let text = try await generate(model: model, content: [ModelContent(role: "user", parts: parts)], feature: .mealPlan)
        do {
            return try MealPlanRefinement.parse(text)
        } catch {
            logger.error("Meal plan answer unusable: \(String(describing: error), privacy: .private)")
            AIDiagnostics.lastFailure = "parse"
            throw AIServiceError.unavailable
        }
    }
}

enum MealPlanGemini {
    /// Loose on purpose (no enums / bounds / maxItems): Gemini rejects stricter schemas with HTTP 400.
    static let schema: Schema = .object(
        properties: [
            "days": .array(
                items: .object(
                    properties: [
                        "day": .integer(description: "Gün numarası, istekteki 'day' değeriyle aynı (0'dan başlar)."),
                        "reason": .string(description: "Bu günün seçimini anlatan tek kısa Türkçe cümle."),
                        "slots": .array(
                            items: .object(
                                properties: [
                                    "meal": .string(description: "kahvalti, ogle veya aksam."),
                                    "recipeId": .string(description: "Yalnızca candidates listesindeki bir id.")
                                ],
                                propertyOrdering: ["meal", "recipeId"]
                            )
                        )
                    ],
                    propertyOrdering: ["day", "reason", "slots"]
                )
            )
        ]
    )

    static let instruction = """
    You are the weekly menu assistant of Ne Yesem?, a Turkish home-cooking app. You receive a draft \
    meal plan and a list of candidate recipes (by id). Improve the plan's balance and variety: spread \
    calories evenly across days, avoid similar dishes on consecutive meals, respect the budget-friendly \
    and light wishes, and prefer recipes with fewer missing ingredients.
    Rules:
    - Use ONLY recipe ids from "candidates". Never invent recipes, ids or titles.
    - A recipe may appear at most once in the whole plan.
    - Put a recipe only into a meal listed in its "meals" field.
    - Never change a slot whose "locked" is true.
    - Keep the same days and meals as the draft; you may move or replace recipes.
    - Return every day with all of its slots and one short Turkish sentence in "reason" (casual "sen" form).
    - Return only JSON matching the schema.
    """

    /// Compact context only: ids, short recipe facts and the user's wishes. No personal data.
    static func prompt(_ request: MealPlanAIRequest) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let json = (try? encoder.encode(request)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        return "Bu taslak menüyü dengele:\n\(json)"
    }
}

// MARK: - Mock

extension MockAIService: MealPlanAI {
    /// Deterministic: keeps every recipe in place and adds a friendly reason per day.
    func refineMealPlan(_ request: MealPlanAIRequest) async throws -> MealPlanAIResponse {
        try await Task.sleep(nanoseconds: Self.responseDelayNanoseconds)
        let days = request.days.map { day in
            MealPlanAIResponse.Day(
                day: day.day,
                reason: "\(day.day + 1). gün: hafif başlangıç, doyurucu bir akşam.",
                slots: day.slots.compactMap { slot in
                    slot.recipeId.map { MealPlanAIResponse.Slot(meal: slot.meal, recipeId: $0) }
                }
            )
        }
        return MealPlanAIResponse(days: days)
    }
}

// MARK: - Client

extension AIClient {
    /// Asks the model to rebalance `plan`. The answer is validated (ids from the candidate list
    /// only, suitable meals, no repeats, locks kept, allergy-safe); any problem throws, and the
    /// caller keeps the deterministic plan.
    func refineMealPlan(_ plan: MealPlan, planner: MealPlanner) async throws(AIServiceError) -> MealPlan {
        let access = try await checkAccess(.mealPlan)
        guard let provider = service as? MealPlanAI else { throw .notConfigured }
        guard !plan.isEmpty else { throw .nothingFound }
        let request = planner.aiRequest(for: plan)
        let response: MealPlanAIResponse
        do {
            response = try await provider.refineMealPlan(request)
        } catch let error as AIServiceError {
            throw error
        } catch {
            throw .unavailable
        }
        try confirmAccess(access)
        do {
            let validated = try MealPlanRefinement.apply(
                response,
                to: plan,
                request: request,
                recipes: planner.recipes,
                allergies: planner.preferences.allergies
            )
            gate.recordUse(.mealPlan)
            return validated
        } catch {
            throw .unavailable
        }
    }
}
