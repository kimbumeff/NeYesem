import Foundation

// MARK: - Cook log

/// A recipe the user cooked ("Pişirdim").
public struct CookLogEntry: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let recipeId: String
    public let title: String
    public let cookedAt: Date
    public let servings: Int

    public init(id: UUID = UUID(), recipeId: String, title: String, cookedAt: Date, servings: Int) {
        self.id = id
        self.recipeId = recipeId
        self.title = title
        self.cookedAt = cookedAt
        self.servings = max(1, servings)
    }

    public init(recipe: Recipe, servings: Int? = nil, cookedAt: Date) {
        self.init(recipeId: recipe.id, title: recipe.title, cookedAt: cookedAt, servings: servings ?? recipe.servings)
    }
}

// MARK: - Deduction plan

/// An amount to take off one pantry item, expressed in the item's own unit.
public struct PantryDeduction: Hashable, Sendable {
    public let itemId: UUID
    public let itemName: String
    /// The recipe ingredient this deduction is for.
    public let ingredientName: String
    public let amount: Double
    public let unit: MeasureUnit?
    /// What is left of the item after this and every earlier deduction (never below zero).
    public let remaining: Double

    public init(itemId: UUID, itemName: String, ingredientName: String, amount: Double, unit: MeasureUnit?, remaining: Double) {
        self.itemId = itemId
        self.itemName = itemName
        self.ingredientName = ingredientName
        self.amount = amount
        self.unit = unit
        self.remaining = remaining
    }
}

/// A used ingredient whose pantry amount could not be updated automatically ("elle kontrol et").
public struct ManualCheck: Hashable, Sendable {
    public enum Reason: String, Hashable, Sendable {
        /// Recipe or pantry amount is unknown.
        case unknownQuantity
        /// Units cannot be converted (e.g. adet ↔ gram).
        case incompatibleUnits
    }

    public let itemId: UUID
    public let itemName: String
    public let ingredientName: String
    public let reason: Reason

    public init(itemId: UUID, itemName: String, ingredientName: String, reason: Reason) {
        self.itemId = itemId
        self.itemName = itemName
        self.ingredientName = ingredientName
        self.reason = reason
    }
}

/// What cooking a recipe does to the pantry. Pure data; apply it with `applied(to:at:)`.
public struct CookDeductionPlan: Hashable, Sendable {
    public let deductions: [PantryDeduction]
    /// Items used up (remaining ≤ 0); they should be removed from the pantry.
    public let removals: [UUID]
    public let manualChecks: [ManualCheck]

    public init(deductions: [PantryDeduction], removals: [UUID], manualChecks: [ManualCheck]) {
        self.deductions = deductions
        self.removals = removals
        self.manualChecks = manualChecks
    }

    public var isEmpty: Bool { deductions.isEmpty && manualChecks.isEmpty }

    /// A new inventory with deductions applied and used-up items removed. Never mutates `inventory`.
    public func applied(to inventory: [InventoryItem], at date: Date) -> [InventoryItem] {
        let removed = Set(removals)
        var finalAmounts: [UUID: Double] = [:]
        for deduction in deductions { finalAmounts[deduction.itemId] = deduction.remaining }
        return inventory.compactMap { item -> InventoryItem? in
            if removed.contains(item.id) { return nil }
            guard let remaining = finalAmounts[item.id] else { return item }
            // Freshness (expiry, storage) stays: cooking does not restock.
            return item.withAmount(remaining, unit: item.unit, at: date)
        }
    }

    /// Like `applied(to:at:)`, plus amounts the user set by hand for `manualChecks` items:
    /// item id → what is left in the item's own unit. Zero (or less) removes the item.
    /// Ids that are not manual checks are ignored, so the automatic plan cannot be overridden.
    public func applied(to inventory: [InventoryItem], at date: Date, manualRemaining: [UUID: Double]) -> [InventoryItem] {
        let base = applied(to: inventory, at: date)
        let checkIds = Set(manualChecks.map(\.itemId))
        let overrides = manualRemaining.filter { checkIds.contains($0.key) && $0.value.isFinite }
        guard !overrides.isEmpty else { return base }
        return base.compactMap { item -> InventoryItem? in
            guard let left = overrides[item.id] else { return item }
            guard left > CookDeductionPlanner.usedUpEpsilon else { return nil }
            return item.withAmount(ServingScaler.cleaned(left), unit: item.unit, at: date)
        }
    }
}

/// Works out which pantry items a cooked recipe used, matching names exactly like `RecipeMatcher`.
public enum CookDeductionPlanner {
    /// Amounts at or below this count as used up (absorbs floating-point noise).
    static let usedUpEpsilon = 1e-6

    /// - Parameters:
    ///   - servings: servings actually cooked; the recipe's own servings when nil.
    ///   - includeOptional: also deduct optional ingredients (garnish) found in the pantry.
    ///   - alwaysAvailable: names never deducted (water, salt), as in `RecipeMatcher`.
    public static func plan(
        for recipe: Recipe,
        servings: Int? = nil,
        inventory: [InventoryItem],
        includeOptional: Bool = false,
        alwaysAvailable: Set<String> = ["su", "tuz"]
    ) -> CookDeductionPlan {
        let factor = ServingScaler.factor(from: recipe.servings, to: servings ?? recipe.servings)
        let free = Set(alwaysAvailable.map(TextNormalizer.normalizeIngredient))
        var state = PlanState(inventory: inventory)
        for ingredient in recipe.ingredients {
            if ingredient.isOptional && !includeOptional { continue }
            if free.contains(TextNormalizer.normalizeIngredient(ingredient.name)) { continue }
            guard let item = pantryItem(for: ingredient, in: inventory) else { continue }
            state.use(ingredient, from: item, factor: factor)
        }
        return state.plan
    }

    /// The pantry item that satisfies the ingredient: accepted names in order (main name first),
    /// an exact name before a variety, pantry order as the tie-breaker.
    static func pantryItem(for ingredient: RecipeIngredient, in inventory: [InventoryItem]) -> InventoryItem? {
        let owned = inventory.map { (item: $0, name: TextNormalizer.normalizeIngredient($0.normalizedName)) }
        for accepted in ingredient.acceptedNames {
            let wanted = TextNormalizer.normalizeIngredient(accepted)
            if let exact = owned.first(where: { $0.name == wanted }) { return exact.item }
            if let variety = owned.first(where: { IngredientMatcher.matchesNormalized($0.name, wanted) }) {
                return variety.item
            }
        }
        return nil
    }
}

/// Running remainders while a plan is built (one pantry item may feed several ingredients).
struct PlanState {
    private var remaining: [UUID: Double] = [:]
    private var deductions: [PantryDeduction] = []
    private var manualChecks: [ManualCheck] = []
    private var removalOrder: [UUID] = []

    init(inventory: [InventoryItem]) {
        for item in inventory {
            if let quantity = item.quantity { remaining[item.id] = quantity }
        }
    }

    mutating func use(_ ingredient: RecipeIngredient, from item: InventoryItem, factor: Double) {
        guard let needed = ingredient.quantity.map({ $0 * factor }), let available = remaining[item.id] else {
            check(item, ingredient, .unknownQuantity)
            return
        }
        // Pieces ↔ weight are estimated here; the plan is shown for confirmation before it applies.
        let converted = KitchenUnits.estimatedConvert(
            needed,
            from: ingredient.unit ?? .adet,
            to: item.unit ?? .adet,
            ingredient: item.normalizedName
        )
        guard let amount = converted else {
            check(item, ingredient, .incompatibleUnits)
            return
        }
        let left = max(0, ServingScaler.cleaned(available - amount))
        remaining[item.id] = left
        deductions.append(PantryDeduction(
            itemId: item.id,
            itemName: item.displayName,
            ingredientName: ingredient.name,
            amount: ServingScaler.cleaned(min(amount, available)),
            unit: item.unit,
            remaining: left
        ))
        if left <= CookDeductionPlanner.usedUpEpsilon, !removalOrder.contains(item.id) {
            removalOrder.append(item.id)
        }
    }

    private mutating func check(_ item: InventoryItem, _ ingredient: RecipeIngredient, _ reason: ManualCheck.Reason) {
        manualChecks.append(ManualCheck(
            itemId: item.id,
            itemName: item.displayName,
            ingredientName: ingredient.name,
            reason: reason
        ))
    }

    var plan: CookDeductionPlan {
        CookDeductionPlan(deductions: deductions, removals: removalOrder, manualChecks: manualChecks)
    }
}

// MARK: - Cooking time habit

/// When the user usually cooks (roadmap #61), from "Pişirdiklerim": the median time of day of the
/// recent dinners, so the "Akşam ne pişirsem?" reminder can come an hour before.
public enum CookTimeHabit {
    /// Fewer entries than this say nothing about a habit.
    public static let minimumEntries = 4
    /// Only the most recent entries count (habits change).
    public static let window = 30
    /// Dinner hours considered; breakfasts and midnight snacks are left out.
    static let dinnerHours = 16...23

    /// Minutes after midnight of the typical dinner, or nil without a clear habit.
    public static func typicalDinnerMinute(_ entries: [CookLogEntry], calendar: Calendar) -> Int? {
        let minutes = entries
            .sorted { $0.cookedAt > $1.cookedAt }
            .prefix(window)
            .compactMap { entry -> Int? in
                let parts = calendar.dateComponents([.hour, .minute], from: entry.cookedAt)
                guard let hour = parts.hour, dinnerHours.contains(hour) else { return nil }
                return hour * 60 + (parts.minute ?? 0)
            }
            .sorted()
        guard minutes.count >= minimumEntries else { return nil }
        return minutes[minutes.count / 2]
    }

    /// Reminder time an hour before the typical dinner, rounded down to a quarter hour.
    public static func suggestedReminderMinute(_ entries: [CookLogEntry], calendar: Calendar) -> Int? {
        typicalDinnerMinute(entries, calendar: calendar).map { max(0, ($0 - 60) / 15 * 15) }
    }
}
