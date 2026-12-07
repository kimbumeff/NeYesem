import Foundation

// Optional AI touch on a deterministic meal plan. The model only reorders / swaps recipes by id
// from a list we send; every answer is validated here and rejected as a whole on any problem, so
// the caller simply keeps the deterministic plan.

// MARK: - Request

/// A recipe the model may pick. Only ids, short facts and the meals it may fill.
public struct MealPlanAICandidate: Codable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let category: String
    public let kcal: Int?
    public let minutes: Int
    public let missingCount: Int
    public let budgetFriendly: Bool
    public let light: Bool
    /// Raw `MealPlanTime` values this recipe may fill.
    public let meals: [String]

    public init(
        id: String, title: String, category: String, kcal: Int?, minutes: Int, missingCount: Int,
        budgetFriendly: Bool, light: Bool, meals: [String]
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.kcal = kcal
        self.minutes = minutes
        self.missingCount = missingCount
        self.budgetFriendly = budgetFriendly
        self.light = light
        self.meals = meals
    }
}

public struct MealPlanAIRequestSlot: Codable, Hashable, Sendable {
    public let meal: String
    public let recipeId: String?
    public let locked: Bool

    public init(meal: String, recipeId: String?, locked: Bool) {
        self.meal = meal
        self.recipeId = recipeId
        self.locked = locked
    }
}

public struct MealPlanAIRequestDay: Codable, Hashable, Sendable {
    public let day: Int
    public let slots: [MealPlanAIRequestSlot]

    public init(day: Int, slots: [MealPlanAIRequestSlot]) {
        self.day = day
        self.slots = slots
    }
}

/// Everything the model sees: no names, emails or pantry contents beyond counts.
public struct MealPlanAIRequest: Codable, Hashable, Sendable {
    public let days: [MealPlanAIRequestDay]
    public let candidates: [MealPlanAICandidate]
    public let servings: Int
    public let budgetFriendly: Bool
    public let light: Bool
    /// Display names, for the model's awareness only (safety is checked here, not by the model).
    public let allergies: [String]

    public init(
        days: [MealPlanAIRequestDay], candidates: [MealPlanAICandidate], servings: Int,
        budgetFriendly: Bool, light: Bool, allergies: [String]
    ) {
        self.days = days
        self.candidates = candidates
        self.servings = servings
        self.budgetFriendly = budgetFriendly
        self.light = light
        self.allergies = allergies
    }

    public var candidateIds: Set<String> { Set(candidates.map(\.id)) }
}

extension MealPlanner {
    /// Default cap on candidates sent to the model (keeps the prompt small).
    public static let maxAICandidates = 45

    /// The current plan plus the best alternatives per meal, capped at `maxCandidates`.
    public func aiRequest(for plan: MealPlan, maxCandidates: Int = MealPlanner.maxAICandidates) -> MealPlanAIRequest {
        let context = Context(planner: self, options: plan.options, seed: plan.seed)
        var ids = plan.recipeIds.filter { context.byId[$0] != nil }
        let planned = Set(ids)
        let perMeal = plan.options.mealTimes.map { time in
            context.ranked(for: time, sequence: [], index: 0, excluding: planned, kcalTarget: plan.options.kcalTarget(for: time))
        }
        var seen = planned
        // Round-robin over meals so every meal gets alternatives before the cap is hit.
        var cursor = 0
        while ids.count < maxCandidates, perMeal.contains(where: { cursor < $0.count }) {
            for list in perMeal where cursor < list.count && ids.count < maxCandidates {
                let id = list[cursor].recipe.id
                if seen.insert(id).inserted { ids.append(id) }
            }
            cursor += 1
        }
        let candidates = ids.compactMap { id in context.byId[id].map { Self.aiCandidate($0) } }
        let days = plan.days.map { day in
            MealPlanAIRequestDay(day: day.index, slots: day.slots.map {
                MealPlanAIRequestSlot(meal: $0.key.time.rawValue, recipeId: $0.recipeId, locked: $0.isLocked)
            })
        }
        return MealPlanAIRequest(
            days: days,
            candidates: candidates,
            servings: plan.options.servings,
            budgetFriendly: plan.options.budgetFriendly,
            light: plan.options.light,
            allergies: preferences.allergies.map(\.displayName).sorted()
        )
    }

    static func aiCandidate(_ match: RecipeMatch) -> MealPlanAICandidate {
        let recipe = match.recipe
        return MealPlanAICandidate(
            id: recipe.id,
            title: recipe.title,
            category: recipe.category.rawValue,
            kcal: recipe.nutrition?.kcal,
            minutes: recipe.cookingTimeMinutes,
            missingCount: match.missingCount,
            budgetFriendly: recipe.occasions.contains(.butce) || recipe.dietaryTags.contains(.ekonomik),
            light: recipe.occasions.contains(.hafif),
            meals: MealPlanTime.allCases.filter { $0.accepts(recipe.category) }.map(\.rawValue)
        )
    }
}

// MARK: - Response

public struct MealPlanAIResponse: Codable, Hashable, Sendable {
    public struct Slot: Codable, Hashable, Sendable {
        public let meal: String
        public let recipeId: String

        public init(meal: String, recipeId: String) {
            self.meal = meal
            self.recipeId = recipeId
        }
    }

    public struct Day: Codable, Hashable, Sendable {
        public let day: Int
        public let reason: String?
        public let slots: [Slot]

        public init(day: Int, reason: String?, slots: [Slot]) {
            self.day = day
            self.reason = reason
            self.slots = slots
        }
    }

    public let days: [Day]

    public init(days: [Day]) {
        self.days = days
    }
}

public enum MealPlanRefinementError: Error, Equatable, Sendable {
    case invalidJSON
    case empty
    case invalidDay(Int)
    case invalidMeal(String)
    case unknownRecipe(String)
    case unsuitableRecipe(String)
    case unsafeRecipe(String)
    case lockedSlotChanged(String)
    case duplicateRecipe(String)
}

public enum MealPlanRefinement {
    public static let maxReasonLength = 120

    /// Decodes the model answer (code fences and surrounding prose tolerated).
    public static func parse(_ text: String) throws(MealPlanRefinementError) -> MealPlanAIResponse {
        guard let json = AIResponseParser.extractJSON(text), let data = json.data(using: .utf8) else {
            throw .invalidJSON
        }
        do {
            return try JSONDecoder().decode(MealPlanAIResponse.self, from: data)
        } catch {
            throw .invalidJSON
        }
    }

    /// Applies a validated answer. Slots the model left out keep their recipe; reasons become day
    /// notes. Throws on any id outside `request`, unsuitable or unsafe recipe, changed lock or
    /// repeated recipe.
    public static func apply(
        _ response: MealPlanAIResponse,
        to plan: MealPlan,
        request: MealPlanAIRequest,
        recipes: [Recipe],
        allergies: Set<Allergen>
    ) throws(MealPlanRefinementError) -> MealPlan {
        let allowed = request.candidateIds
        let byId = Dictionary(recipes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var assignments: [MealPlanSlotKey: String] = [:]
        var notes: [Int: String] = [:]
        for day in response.days {
            guard plan.days.contains(where: { $0.index == day.day }) else { throw .invalidDay(day.day) }
            if let reason = cleanedReason(day.reason) { notes[day.day] = reason }
            for slot in day.slots {
                let key = try validatedKey(slot, day: day.day, plan: plan)
                let recipe = try validatedRecipe(slot.recipeId, for: key, allowed: allowed, byId: byId, allergies: allergies)
                if let current = plan.slot(key), current.isLocked, current.recipeId != recipe.id {
                    throw .lockedSlotChanged(key.id)
                }
                assignments[key] = recipe.id
            }
        }
        guard !assignments.isEmpty || !notes.isEmpty else { throw .empty }
        let days = plan.days.map { day in
            MealPlanDay(
                index: day.index,
                slots: day.slots.map { slot in assignments[slot.key].map { slot.with(recipeId: $0) } ?? slot },
                note: notes[day.index] ?? day.note
            )
        }
        let ids = days.flatMap(\.slots).compactMap(\.recipeId)
        var seen = Set<String>()
        for id in ids {
            guard seen.insert(id).inserted else { throw .duplicateRecipe(id) }
        }
        return plan.with(days: days, isAIRefined: true)
    }

    static func validatedKey(
        _ slot: MealPlanAIResponse.Slot,
        day: Int,
        plan: MealPlan
    ) throws(MealPlanRefinementError) -> MealPlanSlotKey {
        guard let time = MealPlanTime(lenient: slot.meal), plan.options.mealTimes.contains(time) else {
            throw .invalidMeal(slot.meal)
        }
        return MealPlanSlotKey(day: day, time: time)
    }

    static func validatedRecipe(
        _ id: String,
        for key: MealPlanSlotKey,
        allowed: Set<String>,
        byId: [String: Recipe],
        allergies: Set<Allergen>
    ) throws(MealPlanRefinementError) -> Recipe {
        let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard allowed.contains(trimmed), let recipe = byId[trimmed] else { throw .unknownRecipe(trimmed) }
        guard key.time.accepts(recipe.category) else { throw .unsuitableRecipe(trimmed) }
        guard AllergyGuard.isSafe(recipe, for: allergies) else { throw .unsafeRecipe(trimmed) }
        return recipe
    }

    /// One trimmed line, length-limited; `nil` when empty.
    static func cleanedReason(_ text: String?) -> String? {
        guard let text else { return nil }
        let line = text.components(separatedBy: .newlines).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { return nil }
        return line.count > maxReasonLength ? String(line.prefix(maxReasonLength - 1)) + "…" : line
    }
}
