import Foundation

// Weekly meal plan ("Haftalık menü") value types. Pure and Codable; `MealPlanner` builds them.

// MARK: - Meal times

/// A meal of the day the plan can fill. Raw values are persisted and must never change.
public enum MealPlanTime: String, Codable, CaseIterable, Comparable, Sendable {
    case kahvalti, ogle, aksam

    public var displayName: String {
        switch self {
        case .kahvalti: return "Kahvaltı"
        case .ogle: return "Öğle"
        case .aksam: return "Akşam"
        }
    }

    /// Order within a day.
    var order: Int {
        switch self {
        case .kahvalti: return 0
        case .ogle: return 1
        case .aksam: return 2
        }
    }

    public static func < (lhs: MealPlanTime, rhs: MealPlanTime) -> Bool { lhs.order < rhs.order }

    /// Categories that belong to this meal; they always win over `fallbackCategories`.
    public var preferredCategories: Set<RecipeCategory> {
        switch self {
        case .kahvalti: return [.kahvalti]
        case .ogle: return [.corba, .salata, .makarna, .anaYemek]
        case .aksam: return [.anaYemek, .makarna, .corba]
        }
    }

    /// Used only when no preferred recipe is left (strict allergies, small catalogs).
    public var fallbackCategories: Set<RecipeCategory> {
        switch self {
        case .kahvalti: return [.atistirmalik, .salata, .corba]
        case .ogle: return [.atistirmalik]
        case .aksam: return [.salata]
        }
    }

    /// True when a recipe of `category` may fill this meal at all.
    public func accepts(_ category: RecipeCategory) -> Bool {
        preferredCategories.contains(category) || fallbackCategories.contains(category)
    }

    /// Typical per-serving energy for this meal (kcal), used to balance a day.
    public var kcalTarget: Int {
        switch self {
        case .kahvalti: return 400
        case .ogle: return 550
        case .aksam: return 650
        }
    }

    /// Lenient parse of model output: raw value or Turkish name ("Öğle", "aksam yemegi").
    public init?(lenient text: String) {
        let folded = TextSearch.fold(text)
        if let exact = MealPlanTime(rawValue: folded) {
            self = exact
            return
        }
        guard let match = MealPlanTime.allCases.first(where: { folded.hasPrefix(TextSearch.fold($0.displayName)) }) else {
            return nil
        }
        self = match
    }
}

// MARK: - Options

/// What the user asked for on the setup card.
public struct MealPlanOptions: Codable, Hashable, Sendable {
    public static let dayRange: ClosedRange<Int> = 1...7
    public static let servingsRange: ClosedRange<Int> = 1...12

    public let days: Int
    /// Sorted, without duplicates. May be empty (the plan is empty then).
    public let mealTimes: [MealPlanTime]
    public let servings: Int
    /// Prefer recipes marked "Bütçe Dostu" / "Ekonomik".
    public let budgetFriendly: Bool
    /// Prefer recipes marked "Hafif" and lower calorie targets.
    public let light: Bool
    /// Prefer recipes the pantry can (nearly) cook: fewer things to buy.
    public let preferPantry: Bool
    /// Leave out recipes with disliked ingredients.
    public let excludeDisliked: Bool

    public init(
        days: Int = 7,
        mealTimes: [MealPlanTime] = MealPlanTime.allCases,
        servings: Int = 2,
        budgetFriendly: Bool = false,
        light: Bool = false,
        preferPantry: Bool = true,
        excludeDisliked: Bool = true
    ) {
        self.days = min(max(days, Self.dayRange.lowerBound), Self.dayRange.upperBound)
        self.mealTimes = Array(Set(mealTimes)).sorted()
        self.servings = min(max(servings, Self.servingsRange.lowerBound), Self.servingsRange.upperBound)
        self.budgetFriendly = budgetFriendly
        self.light = light
        self.preferPantry = preferPantry
        self.excludeDisliked = excludeDisliked
    }

    public static let standard = MealPlanOptions()

    private enum CodingKeys: String, CodingKey {
        case days, mealTimes, servings, budgetFriendly, light, preferPantry, excludeDisliked
    }

    /// Clamps stored values and drops meal times written by a newer version.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawTimes = try c.decodeIfPresent([String].self, forKey: .mealTimes) ?? MealPlanTime.allCases.map(\.rawValue)
        self.init(
            days: try c.decodeIfPresent(Int.self, forKey: .days) ?? 7,
            mealTimes: rawTimes.compactMap(MealPlanTime.init(rawValue:)),
            servings: try c.decodeIfPresent(Int.self, forKey: .servings) ?? 2,
            budgetFriendly: try c.decodeIfPresent(Bool.self, forKey: .budgetFriendly) ?? false,
            light: try c.decodeIfPresent(Bool.self, forKey: .light) ?? false,
            preferPantry: try c.decodeIfPresent(Bool.self, forKey: .preferPantry) ?? true,
            excludeDisliked: try c.decodeIfPresent(Bool.self, forKey: .excludeDisliked) ?? true
        )
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(days, forKey: .days)
        try c.encode(mealTimes.map(\.rawValue), forKey: .mealTimes)
        try c.encode(servings, forKey: .servings)
        try c.encode(budgetFriendly, forKey: .budgetFriendly)
        try c.encode(light, forKey: .light)
        try c.encode(preferPantry, forKey: .preferPantry)
        try c.encode(excludeDisliked, forKey: .excludeDisliked)
    }

    /// Returns a copy with only the given fields changed.
    public func with(
        days: Int? = nil,
        mealTimes: [MealPlanTime]? = nil,
        servings: Int? = nil,
        budgetFriendly: Bool? = nil,
        light: Bool? = nil,
        preferPantry: Bool? = nil,
        excludeDisliked: Bool? = nil
    ) -> MealPlanOptions {
        MealPlanOptions(
            days: days ?? self.days,
            mealTimes: mealTimes ?? self.mealTimes,
            servings: servings ?? self.servings,
            budgetFriendly: budgetFriendly ?? self.budgetFriendly,
            light: light ?? self.light,
            preferPantry: preferPantry ?? self.preferPantry,
            excludeDisliked: excludeDisliked ?? self.excludeDisliked
        )
    }

    /// Copy with `time` switched on or off.
    public func toggling(_ time: MealPlanTime) -> MealPlanOptions {
        let times = mealTimes.contains(time) ? mealTimes.filter { $0 != time } : mealTimes + [time]
        return with(mealTimes: times)
    }

    /// Energy target for one serving of `time` (lower when "Hafif" is on).
    public func kcalTarget(for time: MealPlanTime) -> Int {
        light ? Int((Double(time.kcalTarget) * 0.8).rounded()) : time.kcalTarget
    }
}

// MARK: - Plan

/// Identifies one meal of the plan ("2. gün akşam").
public struct MealPlanSlotKey: Codable, Hashable, Sendable {
    /// 0-based day index.
    public let day: Int
    public let time: MealPlanTime

    public init(day: Int, time: MealPlanTime) {
        self.day = day
        self.time = time
    }

    /// Stable text id ("0-aksam"), handy for accessibility identifiers.
    public var id: String { "\(day)-\(time.rawValue)" }
}

public struct MealPlanSlot: Codable, Hashable, Sendable, Identifiable {
    public let key: MealPlanSlotKey
    /// `nil` when no suitable recipe was left for this meal.
    public let recipeId: String?
    /// Locked slots survive "Tümünü yeniden oluştur" and AI refinement.
    public let isLocked: Bool

    public init(key: MealPlanSlotKey, recipeId: String?, isLocked: Bool = false) {
        self.key = key
        self.recipeId = recipeId
        self.isLocked = recipeId == nil ? false : isLocked
    }

    public var id: String { key.id }

    public func with(recipeId: String?) -> MealPlanSlot {
        MealPlanSlot(key: key, recipeId: recipeId, isLocked: isLocked)
    }

    public func with(isLocked: Bool) -> MealPlanSlot {
        MealPlanSlot(key: key, recipeId: recipeId, isLocked: isLocked)
    }
}

public struct MealPlanDay: Codable, Hashable, Sendable, Identifiable {
    public let index: Int
    public let slots: [MealPlanSlot]
    /// One-line explanation from the AI refinement; `nil` for deterministic plans.
    public let note: String?

    public init(index: Int, slots: [MealPlanSlot], note: String? = nil) {
        self.index = index
        self.slots = slots
        self.note = note
    }

    public var id: Int { index }

    public func with(slots: [MealPlanSlot]) -> MealPlanDay {
        MealPlanDay(index: index, slots: slots, note: note)
    }

    public func with(note: String?) -> MealPlanDay {
        MealPlanDay(index: index, slots: slots, note: note)
    }
}

public struct MealPlan: Codable, Hashable, Sendable {
    public let options: MealPlanOptions
    public let days: [MealPlanDay]
    /// Seed of the deterministic generator that produced the plan.
    public let seed: UInt64
    public let createdAt: Date
    /// True after an AI refinement was validated and applied.
    public let isAIRefined: Bool

    public init(options: MealPlanOptions, days: [MealPlanDay], seed: UInt64, createdAt: Date, isAIRefined: Bool = false) {
        self.options = options
        self.days = days
        self.seed = seed
        self.createdAt = createdAt
        self.isAIRefined = isAIRefined
    }

    /// Every slot, in eating order (day by day, breakfast first).
    public var slots: [MealPlanSlot] { days.flatMap(\.slots) }

    /// Filled recipe ids in eating order.
    public var recipeIds: [String] { slots.compactMap(\.recipeId) }

    public var isEmpty: Bool { recipeIds.isEmpty }

    public func slot(_ key: MealPlanSlotKey) -> MealPlanSlot? {
        slots.first { $0.key == key }
    }

    /// Locked slots and their recipes.
    public var lockedRecipes: [MealPlanSlotKey: String] {
        slots.reduce(into: [:]) { result, slot in
            if slot.isLocked, let id = slot.recipeId { result[slot.key] = id }
        }
    }

    /// Copy with `transform` applied to the slot at `key`.
    public func updatingSlot(_ key: MealPlanSlotKey, _ transform: (MealPlanSlot) -> MealPlanSlot) -> MealPlan {
        with(days: days.map { day in
            day.with(slots: day.slots.map { $0.key == key ? transform($0) : $0 })
        })
    }

    public func replacing(_ key: MealPlanSlotKey, recipeId: String?) -> MealPlan {
        updatingSlot(key) { $0.with(recipeId: recipeId) }
    }

    public func togglingLock(_ key: MealPlanSlotKey) -> MealPlan {
        updatingSlot(key) { $0.with(isLocked: !$0.isLocked) }
    }

    public func with(days: [MealPlanDay], isAIRefined: Bool? = nil) -> MealPlan {
        MealPlan(
            options: options,
            days: days,
            seed: seed,
            createdAt: createdAt,
            isAIRefined: isAIRefined ?? self.isAIRefined
        )
    }

    /// Sum of known per-serving calories for a day; `nil` when no recipe of the day has nutrition.
    public func kcal(ofDay index: Int, recipes: [String: Recipe]) -> Int? {
        guard let day = days.first(where: { $0.index == index }) else { return nil }
        let values = day.slots.compactMap { $0.recipeId.flatMap { recipes[$0]?.nutrition?.kcal } }
        return values.isEmpty ? nil : values.reduce(0, +)
    }
}
