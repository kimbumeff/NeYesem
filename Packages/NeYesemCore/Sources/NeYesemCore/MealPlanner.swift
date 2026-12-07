import Foundation

/// Deterministic weekly meal planner (no AI). Same inputs and seed → same plan.
///
/// Rules, in order of strength:
/// 1. Safety: only recipes that pass `RecipeFilter` (allergies via `AllergyGuard`, dislikes when
///    `excludeDisliked`) are ever used.
/// 2. Each meal gets a category that suits it (`MealPlanTime.preferredCategories`, fallbacks only
///    when nothing preferred is left).
/// 3. Variety: a recipe appears once per plan; no more than two recipes of the same category in a
///    row (relaxed only when nothing else fits).
/// 4. Scoring: pantry use, budget / light wishes, calorie balance per day, favorites, plus a small
///    seeded jitter so "Tümünü yeniden oluştur" gives a fresh week.
public struct MealPlanner: Sendable {
    public let recipes: [Recipe]
    public let pantry: [InventoryItem]
    public let preferences: UserPreferences
    let matcher: RecipeMatcher

    /// Largest random bonus; smaller than the category bonus so it never breaks rule 2.
    static let maxJitter = 1.5
    static let preferredCategoryBonus = 6.0
    static let maxSameCategoryRun = 2

    public init(
        recipes: [Recipe],
        pantry: [InventoryItem],
        preferences: UserPreferences,
        matcher: RecipeMatcher = RecipeMatcher()
    ) {
        self.recipes = recipes
        self.pantry = pantry
        self.preferences = preferences
        self.matcher = matcher
    }

    // MARK: Pool

    /// Safe recipes that can fill at least one meal, ranked by pantry fit.
    public func eligibleMatches(options: MealPlanOptions) -> [RecipeMatch] {
        let filter = RecipeFilter(excludeAllergens: true, excludeDisliked: options.excludeDisliked)
        return filter.apply(matcher.rank(recipes, inventory: pantry), preferences: preferences)
            .filter { match in MealPlanTime.allCases.contains { $0.accepts(match.recipe.category) } }
    }

    // MARK: Generating

    /// Builds a plan. Locked recipes stay in their slots when they are still eligible.
    public func makePlan(
        options: MealPlanOptions,
        seed: UInt64,
        locked: [MealPlanSlotKey: String] = [:],
        createdAt: Date
    ) -> MealPlan {
        let context = Context(planner: self, options: options, seed: seed)
        // Locks outside the requested days / meals or no longer safe are dropped (and not reserved).
        let keptLocks = locked.filter { entry in
            entry.key.day < options.days && options.mealTimes.contains(entry.key.time) && context.byId[entry.value] != nil
        }
        var used = Set(keptLocks.values)
        var sequence: [RecipeCategory?] = []
        var days: [MealPlanDay] = []
        for day in 0..<options.days {
            var slots: [MealPlanSlot] = []
            var dayKcal = 0
            for (position, time) in options.mealTimes.enumerated() {
                let key = MealPlanSlotKey(day: day, time: time)
                let slot: MealPlanSlot
                if let lockedId = keptLocks[key] {
                    slot = MealPlanSlot(key: key, recipeId: lockedId, isLocked: true)
                } else {
                    let target = context.kcalTarget(for: time, position: position, dayKcalSoFar: dayKcal)
                    let best = context.ranked(for: time, sequence: sequence, index: sequence.count,
                                              excluding: used, kcalTarget: target).first
                    slot = MealPlanSlot(key: key, recipeId: best?.recipe.id)
                }
                if let id = slot.recipeId { used.insert(id) }
                let recipe = slot.recipeId.flatMap { context.byId[$0]?.recipe }
                dayKcal += recipe?.nutrition?.kcal ?? 0
                sequence.append(recipe?.category)
                slots.append(slot)
            }
            days.append(MealPlanDay(index: day, slots: slots))
        }
        return MealPlan(options: options, days: days, seed: seed, createdAt: createdAt)
    }

    /// Same options and creation date, fresh seed, locked slots kept.
    public func regenerating(_ plan: MealPlan, seed: UInt64, options: MealPlanOptions? = nil) -> MealPlan {
        makePlan(options: options ?? plan.options, seed: seed, locked: plan.lockedRecipes, createdAt: plan.createdAt)
    }

    // MARK: Swapping

    /// Candidates for `key`, best first: suitable, unused elsewhere in the plan, keeping the
    /// category-run rule with both neighbours. The current recipe is excluded.
    public func alternatives(for key: MealPlanSlotKey, in plan: MealPlan) -> [RecipeMatch] {
        let slots = plan.slots
        guard let index = slots.firstIndex(where: { $0.key == key }) else { return [] }
        let context = Context(planner: self, options: plan.options, seed: plan.seed)
        let used = Set(slots.compactMap(\.recipeId))
        let sequence = slots.map { slot in slot.recipeId.flatMap { context.byId[$0]?.recipe.category } }
        let dayOthers = slots.filter { $0.key.day == key.day && $0.key != key }
        let otherKcal = dayOthers.compactMap { $0.recipeId.flatMap { context.byId[$0]?.recipe.nutrition?.kcal } }
            .reduce(0, +)
        let dayTarget = plan.options.mealTimes.map { plan.options.kcalTarget(for: $0) }.reduce(0, +)
        let target = Context.clampedTarget(dayTarget - otherKcal, base: plan.options.kcalTarget(for: key.time))
        return context.ranked(for: key.time, sequence: sequence, index: index, excluding: used, kcalTarget: target)
    }

    /// "Değiştir": puts the best alternative not in `skipping` into the slot. Returns `nil` for
    /// locked or unknown slots and when no alternative is left.
    public func swapping(_ key: MealPlanSlotKey, in plan: MealPlan, skipping: Set<String> = []) -> MealPlan? {
        guard let slot = plan.slot(key), !slot.isLocked else { return nil }
        guard let next = alternatives(for: key, in: plan).first(where: { !skipping.contains($0.recipe.id) }) else {
            return nil
        }
        return plan.replacing(key, recipeId: next.recipe.id)
    }
}

// MARK: - Scoring context

extension MealPlanner {
    /// Everything one generation pass needs, computed once.
    struct Context {
        let options: MealPlanOptions
        let pool: [RecipeMatch]
        let byId: [String: RecipeMatch]
        let jitter: [String: Double]
        let favorites: Set<String>

        init(planner: MealPlanner, options: MealPlanOptions, seed: UInt64) {
            self.options = options
            pool = planner.eligibleMatches(options: options)
            byId = Dictionary(pool.map { ($0.recipe.id, $0) }, uniquingKeysWith: { first, _ in first })
            favorites = Set(planner.preferences.favoriteRecipeIds)
            var generator = MealPlanRandom(seed: seed)
            // Sorted ids: the jitter of a recipe does not depend on catalog order.
            let ids = pool.map(\.recipe.id).sorted()
            jitter = Dictionary(ids.map { ($0, Double.random(in: 0..<MealPlanner.maxJitter, using: &generator)) },
                                uniquingKeysWith: { first, _ in first })
        }

        /// Candidates for `time` at `index` of `sequence`, best first.
        func ranked(
            for time: MealPlanTime,
            sequence: [RecipeCategory?],
            index: Int,
            excluding used: Set<String>,
            kcalTarget: Int
        ) -> [RecipeMatch] {
            let suitable = pool.filter { time.accepts($0.recipe.category) && !used.contains($0.recipe.id) }
            let varied = suitable.filter {
                !MealPlanner.breaksRun(sequence, at: index, with: $0.recipe.category)
            }
            let candidates = varied.isEmpty ? suitable : varied
            let scored = candidates.map { ($0, score($0, time: time, kcalTarget: kcalTarget)) }
            return scored.sorted { lhs, rhs in
                lhs.1 != rhs.1 ? lhs.1 > rhs.1 : lhs.0.recipe.id < rhs.0.recipe.id
            }.map { $0.0 }
        }

        func score(_ match: RecipeMatch, time: MealPlanTime, kcalTarget: Int) -> Double {
            let recipe = match.recipe
            var total = time.preferredCategories.contains(recipe.category) ? MealPlanner.preferredCategoryBonus : 0
            total -= Double(match.missingCount) * (options.preferPantry ? 2.5 : 0.6)
            if options.preferPantry, match.missingCount == 0 { total += 2 }
            if options.budgetFriendly, recipe.occasions.contains(.butce) || recipe.dietaryTags.contains(.ekonomik) {
                total += 3
            }
            if options.light, recipe.occasions.contains(.hafif) { total += 3 }
            if let kcal = recipe.nutrition?.kcal {
                total -= abs(Double(kcal - kcalTarget)) / 150
            } else {
                total -= 1
            }
            if favorites.contains(recipe.id) { total += 1 }
            return total + (jitter[recipe.id] ?? 0)
        }

        /// The last meal of a day aims at what is left of the day's budget.
        func kcalTarget(for time: MealPlanTime, position: Int, dayKcalSoFar: Int) -> Int {
            let base = options.kcalTarget(for: time)
            guard position > 0, position == options.mealTimes.count - 1 else { return base }
            let dayTarget = options.mealTimes.map { options.kcalTarget(for: $0) }.reduce(0, +)
            return Self.clampedTarget(dayTarget - dayKcalSoFar, base: base)
        }

        static func clampedTarget(_ value: Int, base: Int) -> Int {
            min(max(value, base / 2), base * 3 / 2)
        }
    }

    /// True when putting `category` at `index` would make more than `maxSameCategoryRun`
    /// consecutive recipes of one category (looking at both neighbours).
    static func breaksRun(_ sequence: [RecipeCategory?], at index: Int, with category: RecipeCategory) -> Bool {
        var categories = sequence
        if index < categories.count {
            categories[index] = category
        } else {
            categories.append(category)
        }
        var run = 1
        var cursor = index - 1
        while cursor >= 0, categories[cursor] == category {
            run += 1
            cursor -= 1
        }
        cursor = index + 1
        while cursor < categories.count, categories[cursor] == category {
            run += 1
            cursor += 1
        }
        return run > maxSameCategoryRun
    }
}

// MARK: - Seeded randomness

/// SplitMix64: tiny, fast and identical on every platform, so plans are reproducible.
public struct MealPlanRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        state = seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
