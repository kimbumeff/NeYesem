import Foundation

// Pure planning for local reminders ("Bildirimler"). The app layer turns `PlannedReminder`s into
// UNNotificationRequests; every word of copy and every trigger is decided here so it is tested.

// MARK: - Settings

/// Wall-clock time of day (24h), independent of any date or time zone.
public struct ReminderTime: Codable, Hashable, Sendable {
    public let hour: Int
    public let minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
    }

    public init(date: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        self.init(hour: parts.hour ?? 0, minute: parts.minute ?? 0)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            hour: try container.decode(Int.self, forKey: .hour),
            minute: try container.decode(Int.self, forKey: .minute)
        )
    }

    private enum CodingKeys: String, CodingKey { case hour, minute }

    /// This time on the given day, e.g. for a DatePicker binding.
    public func date(on day: Date, calendar: Calendar) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    /// "18:00"
    public var displayText: String { "\(ReminderPlanner.padded(hour, 2)):\(ReminderPlanner.padded(minute, 2))" }
}

public enum ReminderKind: String, Codable, CaseIterable, Sendable {
    /// "Bunları bitirelim": perishables waiting in the pantry.
    case finishUp = "finishup"
    /// "Akşam ne pişirsem?": daily cooking nudge.
    case dinner
    /// "Alışveriş listesi": weekly, only with pending items.
    case shopping
}

/// User choices for reminders. Everything is off until the user opts in.
public struct ReminderSettings: Codable, Hashable, Sendable {
    public let finishUpEnabled: Bool
    public let finishUpTime: ReminderTime
    public let dinnerEnabled: Bool
    public let dinnerTime: ReminderTime
    public let shoppingEnabled: Bool
    /// Gregorian weekday: 1 = Pazar … 7 = Cumartesi (Calendar convention).
    public let shoppingWeekday: Int
    public let shoppingTime: ReminderTime

    public static let defaultFinishUpTime = ReminderTime(hour: 18, minute: 0)
    public static let defaultDinnerTime = ReminderTime(hour: 17, minute: 30)
    public static let defaultShoppingWeekday = 7
    public static let defaultShoppingTime = ReminderTime(hour: 10, minute: 0)

    public static let `default` = ReminderSettings()

    public init(
        finishUpEnabled: Bool = false,
        finishUpTime: ReminderTime = ReminderSettings.defaultFinishUpTime,
        dinnerEnabled: Bool = false,
        dinnerTime: ReminderTime = ReminderSettings.defaultDinnerTime,
        shoppingEnabled: Bool = false,
        shoppingWeekday: Int = ReminderSettings.defaultShoppingWeekday,
        shoppingTime: ReminderTime = ReminderSettings.defaultShoppingTime
    ) {
        self.finishUpEnabled = finishUpEnabled
        self.finishUpTime = finishUpTime
        self.dinnerEnabled = dinnerEnabled
        self.dinnerTime = dinnerTime
        self.shoppingEnabled = shoppingEnabled
        self.shoppingWeekday = Self.clampedWeekday(shoppingWeekday)
        self.shoppingTime = shoppingTime
    }

    /// Tolerant decoding: missing keys (older app versions) fall back to defaults.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            finishUpEnabled: try c.decodeIfPresent(Bool.self, forKey: .finishUpEnabled) ?? false,
            finishUpTime: try c.decodeIfPresent(ReminderTime.self, forKey: .finishUpTime) ?? Self.defaultFinishUpTime,
            dinnerEnabled: try c.decodeIfPresent(Bool.self, forKey: .dinnerEnabled) ?? false,
            dinnerTime: try c.decodeIfPresent(ReminderTime.self, forKey: .dinnerTime) ?? Self.defaultDinnerTime,
            shoppingEnabled: try c.decodeIfPresent(Bool.self, forKey: .shoppingEnabled) ?? false,
            shoppingWeekday: try c.decodeIfPresent(Int.self, forKey: .shoppingWeekday) ?? Self.defaultShoppingWeekday,
            shoppingTime: try c.decodeIfPresent(ReminderTime.self, forKey: .shoppingTime) ?? Self.defaultShoppingTime
        )
    }

    private enum CodingKeys: String, CodingKey {
        case finishUpEnabled, finishUpTime, dinnerEnabled, dinnerTime, shoppingEnabled, shoppingWeekday, shoppingTime
    }

    public var isAnyEnabled: Bool { finishUpEnabled || dinnerEnabled || shoppingEnabled }

    public func isEnabled(_ kind: ReminderKind) -> Bool {
        switch kind {
        case .finishUp: return finishUpEnabled
        case .dinner: return dinnerEnabled
        case .shopping: return shoppingEnabled
        }
    }

    public func time(for kind: ReminderKind) -> ReminderTime {
        switch kind {
        case .finishUp: return finishUpTime
        case .dinner: return dinnerTime
        case .shopping: return shoppingTime
        }
    }

    public func enabling(_ kind: ReminderKind, _ enabled: Bool) -> ReminderSettings {
        ReminderSettings(
            finishUpEnabled: kind == .finishUp ? enabled : finishUpEnabled,
            finishUpTime: finishUpTime,
            dinnerEnabled: kind == .dinner ? enabled : dinnerEnabled,
            dinnerTime: dinnerTime,
            shoppingEnabled: kind == .shopping ? enabled : shoppingEnabled,
            shoppingWeekday: shoppingWeekday,
            shoppingTime: shoppingTime
        )
    }

    public func withTime(_ time: ReminderTime, for kind: ReminderKind) -> ReminderSettings {
        ReminderSettings(
            finishUpEnabled: finishUpEnabled,
            finishUpTime: kind == .finishUp ? time : finishUpTime,
            dinnerEnabled: dinnerEnabled,
            dinnerTime: kind == .dinner ? time : dinnerTime,
            shoppingEnabled: shoppingEnabled,
            shoppingWeekday: shoppingWeekday,
            shoppingTime: kind == .shopping ? time : shoppingTime
        )
    }

    public func withShoppingWeekday(_ weekday: Int) -> ReminderSettings {
        ReminderSettings(
            finishUpEnabled: finishUpEnabled,
            finishUpTime: finishUpTime,
            dinnerEnabled: dinnerEnabled,
            dinnerTime: dinnerTime,
            shoppingEnabled: shoppingEnabled,
            shoppingWeekday: weekday,
            shoppingTime: shoppingTime
        )
    }

    /// Weekdays in Turkish order (Pazartesi first), as Calendar weekday numbers.
    public static let weekdayOrder: [Int] = [2, 3, 4, 5, 6, 7, 1]

    public static func weekdayName(_ weekday: Int) -> String {
        switch clampedWeekday(weekday) {
        case 1: return "Pazar"
        case 2: return "Pazartesi"
        case 3: return "Salı"
        case 4: return "Çarşamba"
        case 5: return "Perşembe"
        case 6: return "Cuma"
        default: return "Cumartesi"
        }
    }

    static func clampedWeekday(_ weekday: Int) -> Int { min(max(weekday, 1), 7) }
}

// MARK: - Output

public struct PlannedReminder: Identifiable, Hashable, Sendable {
    /// Always starts with `ReminderPlanner.identifierPrefix`; unique within one plan.
    public let id: String
    public let kind: ReminderKind
    public let title: String
    public let body: String
    /// Calendar-trigger components, interpreted in the device's current calendar/time zone.
    public let trigger: DateComponents
    public let repeats: Bool

    public init(id: String, kind: ReminderKind, title: String, body: String, trigger: DateComponents, repeats: Bool) {
        self.id = id
        self.kind = kind
        self.title = title
        self.body = body
        self.trigger = trigger
        self.repeats = repeats
    }

    /// Stable description of everything that affects delivery; stored in the request's userInfo
    /// so an unchanged reminder is not rescheduled.
    public var fingerprint: String {
        let t = trigger
        let parts = [t.year, t.month, t.day, t.weekday, t.hour, t.minute].map { value in value.map { String($0) } ?? "-" }
        return [id, title, body, parts.joined(separator: "."), repeats ? "r" : "o"].joined(separator: "|")
    }
}

/// What to change in the notification center so pending requests match the plan.
public struct ReminderDiff: Equatable, Sendable {
    /// New or changed reminders (adding with an existing identifier replaces that request).
    public let toSchedule: [PlannedReminder]
    /// Our pending identifiers that are no longer planned. Sorted.
    public let toRemove: [String]

    /// - Parameter pendingFingerprints: identifier → stored fingerprint of currently pending
    ///   requests. Identifiers without our prefix are ignored and never removed.
    public init(
        planned: [PlannedReminder],
        pendingFingerprints: [String: String],
        prefix: String = ReminderPlanner.identifierPrefix
    ) {
        let plannedIds = Set(planned.map(\.id))
        toSchedule = planned.filter { pendingFingerprints[$0.id] != $0.fingerprint }
        toRemove = pendingFingerprints.keys
            .filter { $0.hasPrefix(prefix) && !plannedIds.contains($0) }
            .sorted()
    }

    public var isEmpty: Bool { toSchedule.isEmpty && toRemove.isEmpty }
}

// MARK: - Planner

public struct ReminderPlanner: Sendable {
    public static let identifierPrefix = "neyesem.reminder."
    /// A perishable item must have waited at least this many days to be mentioned.
    public static let waitingThresholdDays = 3
    /// How many upcoming "Bunları bitirelim" days are planned ahead (one per day at most).
    public static let finishUpHorizonDays = 3
    /// Item names shown in one notification before "ve N ürün daha".
    static let maxNamesShown = 2
    static let maxShoppingNamesShown = 3

    public static let defaultPerishables: Set<FoodCategory> = [
        .sebzeMeyve, .sutUrunleri, .etTavuk, .balikDeniz, .kahvaltilik, .firin
    ]

    public let calendar: Calendar
    public let perishableCategories: Set<FoodCategory>

    public init(calendar: Calendar, perishableCategories: Set<FoodCategory> = ReminderPlanner.defaultPerishables) {
        self.calendar = calendar
        self.perishableCategories = perishableCategories
    }

    /// - Parameter cookableNow: safe (allergy-filtered) recipes the user can cook right now.
    public func plan(
        settings: ReminderSettings,
        inventory: [InventoryItem],
        shopping: [ShoppingItem],
        cookableNow: [RecipeMatch],
        now: Date
    ) -> [PlannedReminder] {
        let cookable = cookableNow.filter { $0.tier == .canCookNow }
        let finishUp = settings.finishUpEnabled
            ? finishUpReminders(at: settings.finishUpTime, inventory: inventory, cookable: cookable, now: now)
            : []
        let dinner = settings.dinnerEnabled
            ? [dinnerReminder(at: settings.dinnerTime, inventory: inventory, cookableCount: cookable.count)]
            : []
        let weekly = settings.shoppingEnabled
            ? shoppingReminder(settings: settings, shopping: shopping).map { [$0] } ?? []
            : []
        return finishUp + dinner + weekly
    }

    // MARK: Bunları bitirelim

    func finishUpReminders(
        at time: ReminderTime,
        inventory: [InventoryItem],
        cookable: [RecipeMatch],
        now: Date
    ) -> [PlannedReminder] {
        upcomingFireDates(at: time, after: now).compactMap { fireDate in
            finishUpReminder(fireDate: fireDate, inventory: inventory, cookable: cookable)
        }
    }

    func finishUpReminder(fireDate: Date, inventory: [InventoryItem], cookable: [RecipeMatch]) -> PlannedReminder? {
        let waiting = inventory
            .filter { perishableCategories.contains($0.category) }
            .map { (item: $0, days: daysBetween($0.createdAt, fireDate)) }
            .filter { $0.days >= Self.waitingThresholdDays }
            .sorted { lhs, rhs in
                if lhs.item.createdAt != rhs.item.createdAt { return lhs.item.createdAt < rhs.item.createdAt }
                return lhs.item.displayName < rhs.item.displayName
            }
        guard !waiting.isEmpty else { return nil }

        let recipeCount = Self.recipeCount(using: waiting.map(\.item), in: cookable)
        let isSingle = waiting.count == 1
        let shown = waiting.prefix(Self.maxNamesShown).map { "\($0.item.displayName) \($0.days) gündür" }
        let rest = waiting.count - shown.count
        let names = shown.joined(separator: ", ")
        let body = rest > 0
            ? "\(names) dolabında bekliyor; \(rest) ürün daha sırada."
            : "\(names) dolabında bekliyor."
        let recipeSentence: String
        if recipeCount > 0 {
            recipeSentence = "\(isSingle ? "Onunla" : "Bunlarla") yapabileceğin \(recipeCount) tarif var."
        } else {
            recipeSentence = "Bugün \(isSingle ? "onu" : "bunları") değerlendirmeye ne dersin?"
        }

        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let dayKey = Self.padded(parts.year ?? 0, 4) + Self.padded(parts.month ?? 0, 2) + Self.padded(parts.day ?? 0, 2)
        return PlannedReminder(
            id: Self.identifier(.finishUp, suffix: dayKey),
            kind: .finishUp,
            title: isSingle ? "Bunu bitirelim" : "Bunları bitirelim",
            body: "\(body) \(recipeSentence)",
            trigger: DateComponents(
                year: parts.year, month: parts.month, day: parts.day, hour: parts.hour, minute: parts.minute
            ),
            repeats: false
        )
    }

    /// The next `finishUpHorizonDays` occurrences of `time` strictly after `now`.
    func upcomingFireDates(at time: ReminderTime, after now: Date) -> [Date] {
        let today = calendar.startOfDay(for: now)
        let candidates = (0...Self.finishUpHorizonDays).compactMap { offset -> Date? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            return calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day)
        }
        return Array(candidates.filter { $0 > now }.prefix(Self.finishUpHorizonDays))
    }

    func daysBetween(_ start: Date, _ end: Date) -> Int {
        calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }

    /// Cookable recipes that use at least one of the given items (directly or as an accepted substitute).
    static func recipeCount(using items: [InventoryItem], in cookable: [RecipeMatch]) -> Int {
        let names = Set(items.map { TextNormalizer.normalizeIngredient($0.normalizedName) })
        return cookable.filter { match in
            match.owned.contains { ingredient in
                ingredient.acceptedNames.contains { names.contains(TextNormalizer.normalizeIngredient($0)) }
            }
        }.count
    }

    // MARK: Akşam ne pişirsem?

    func dinnerReminder(at time: ReminderTime, inventory: [InventoryItem], cookableCount: Int) -> PlannedReminder {
        let body: String
        if cookableCount > 0 {
            body = "Dolabındakilerle hemen yapabileceğin \(cookableCount) tarif var. Bir göz at."
        } else if inventory.isEmpty {
            body = "Dolabında neler olduğunu ekle, sana uygun tarifleri bulalım."
        } else {
            body = "Tek bir malzeme eksikle yapabileceğin tarifler olabilir. Dolabına bir göz at."
        }
        return PlannedReminder(
            id: Self.identifier(.dinner),
            kind: .dinner,
            title: "Akşam ne pişirsem?",
            body: body,
            trigger: DateComponents(hour: time.hour, minute: time.minute),
            repeats: true
        )
    }

    // MARK: Alışveriş listesi

    func shoppingReminder(settings: ReminderSettings, shopping: [ShoppingItem]) -> PlannedReminder? {
        let pending = shopping.filter { !$0.isChecked }
        guard !pending.isEmpty else { return nil }
        let names = pending.prefix(Self.maxShoppingNamesShown).map(\.displayName)
        let rest = pending.count - names.count
        let subject = rest > 0
            ? "\(names.joined(separator: ", ")) ve \(rest) ürün daha"
            : Self.turkishList(names)
        return PlannedReminder(
            id: Self.identifier(.shopping),
            kind: .shopping,
            title: "Alışveriş listesi",
            body: "\(subject) listende seni bekliyor.",
            trigger: DateComponents(
                hour: settings.shoppingTime.hour,
                minute: settings.shoppingTime.minute,
                weekday: settings.shoppingWeekday
            ),
            repeats: true
        )
    }

    // MARK: Helpers

    static func identifier(_ kind: ReminderKind, suffix: String? = nil) -> String {
        guard let suffix else { return identifierPrefix + kind.rawValue }
        return identifierPrefix + kind.rawValue + "." + suffix
    }

    /// Zero-padded decimal ("7" → "07"); avoids String(format:) differences across platforms.
    static func padded(_ value: Int, _ width: Int) -> String {
        let digits = String(value)
        return String(repeating: "0", count: max(0, width - digits.count)) + digits
    }

    /// "A", "A ve B", "A, B ve C".
    static func turkishList(_ names: [String]) -> String {
        guard let last = names.last else { return "" }
        guard names.count > 1 else { return last }
        return names.dropLast().joined(separator: ", ") + " ve " + last
    }
}
