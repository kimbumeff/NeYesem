import Foundation
import NeYesemCore

/// Optional AI touch on a weekly plan: the model may only reorder / swap recipes by id from the
/// candidate list it is given and add one line of reasoning per day. Everything it returns is
/// validated by `MealPlanRefinement`; on any failure the caller keeps the deterministic plan.
@MainActor
protocol MealPlanAI: AnyObject {
    func refineMealPlan(_ request: MealPlanAIRequest) async throws -> MealPlanAIResponse
}

enum MealPlanGemini {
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
