import Foundation

public enum EngagementNotificationKind: String, Codable, CaseIterable, Sendable {
    /// "Dolabındakilerle X yapabilirsin" around dinner time, the day after the last visit.
    case dinnerIdea
    /// Sunday late morning: plan the week's menu.
    case weeklyMenu
    /// After 3 idle days: a gentle "mutfak seni özledi".
    case reengagement
}

public struct EngagementNotification: Identifiable, Hashable, Sendable {
    /// `engage.<kind>.<yyyy-MM-dd>`; unique within one plan (one notification per day).
    public let id: String
    public let kind: EngagementNotificationKind
    public let title: String
    public let body: String
    public let fireDate: Date

    public init(id: String, kind: EngagementNotificationKind, title: String, body: String, fireDate: Date) {
        self.id = id
        self.kind = kind
        self.title = title
        self.body = body
        self.fireDate = fireDate
    }
}

/// Plans helpful, low-frequency local notifications for the coming days. Pure: the app
/// re-plans every time it goes to the background (and cancels them when it comes back), so the
/// plan always assumes "the user was last here at `lastOpenedAt`".
///
/// Rules:
/// - nothing on the day of the last visit (the user has already opened the app today);
/// - at most one notification per calendar day (re-engagement > weekly menu > dinner idea);
/// - dinner idea (17:30) only the day after the last visit and only with a cookable recipe;
/// - weekly menu on the next Sunday at 11:00;
/// - re-engagement 3 days after the last visit, at the same clock time;
/// - quiet hours 22:00–08:00: anything inside moves to 08:00 that/next morning.
public struct EngagementNotificationPlanner: Sendable {
    public static let identifierPrefix = "engage."

    public let calendar: Calendar
    public let quietStartHour: Int
    public let quietEndHour: Int
    public let horizonDays: Int
    public let idleDaysBeforeReengagement: Int
    public let dinnerTime: (hour: Int, minute: Int)
    public let weeklyMenuTime: (hour: Int, minute: Int)
    /// Gregorian weekday (1 = Sunday).
    public let weeklyMenuWeekday: Int

    public init(
        calendar: Calendar,
        quietStartHour: Int = 22,
        quietEndHour: Int = 8,
        horizonDays: Int = 7,
        idleDaysBeforeReengagement: Int = 3,
        dinnerTime: (hour: Int, minute: Int) = (17, 30),
        weeklyMenuTime: (hour: Int, minute: Int) = (11, 0),
        weeklyMenuWeekday: Int = 1
    ) {
        self.calendar = calendar
        self.quietStartHour = quietStartHour
        self.quietEndHour = quietEndHour
        self.horizonDays = max(1, horizonDays)
        self.idleDaysBeforeReengagement = max(1, idleDaysBeforeReengagement)
        self.dinnerTime = dinnerTime
        self.weeklyMenuTime = weeklyMenuTime
        self.weeklyMenuWeekday = weeklyMenuWeekday
    }

    /// - Parameters:
    ///   - lastOpenedAt: last time the app was in the foreground (usually `now`).
    ///   - cookableRecipeTitle: a recipe the pantry can make right now, if any.
    ///   - includeDinnerIdea: `false` when the user's own dinner reminder already covers it.
    public func plan(
        now: Date,
        lastOpenedAt: Date,
        cookableRecipeTitle: String?,
        includeDinnerIdea: Bool = true
    ) -> [EngagementNotification] {
        let recipe = cookableRecipeTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        let usableRecipe = (recipe?.isEmpty ?? true) ? nil : recipe
        let visitDay = calendar.startOfDay(for: lastOpenedAt)
        guard let horizonEnd = calendar.date(byAdding: .day, value: horizonDays, to: calendar.startOfDay(for: now)) else {
            return []
        }

        var candidates: [EngagementNotification] = []
        if let reengage = reengagement(after: lastOpenedAt, recipe: usableRecipe) {
            candidates.append(reengage)
        }
        if let weekly = weeklyMenu(after: max(now, lastOpenedAt)) {
            candidates.append(weekly)
        }
        if includeDinnerIdea, let usableRecipe, let dinner = dinnerIdea(dayAfter: visitDay, recipe: usableRecipe) {
            candidates.append(dinner)
        }

        var usedDays: Set<Date> = []
        var result: [EngagementNotification] = []
        for candidate in candidates.sorted(by: { priority($0.kind) < priority($1.kind) }) {
            let day = calendar.startOfDay(for: candidate.fireDate)
            guard candidate.fireDate > now,
                  candidate.fireDate < horizonEnd,
                  day != visitDay,
                  !usedDays.contains(day) else { continue }
            usedDays.insert(day)
            result.append(candidate)
        }
        return result.sorted { $0.fireDate < $1.fireDate }
    }

    // MARK: Candidates

    private func dinnerIdea(dayAfter visitDay: Date, recipe: String) -> EngagementNotification? {
        guard let nextDay = calendar.date(byAdding: .day, value: 1, to: visitDay),
              let fire = time(dinnerTime, on: nextDay) else { return nil }
        return make(
            .dinnerIdea,
            title: "Akşama ne pişirsek?",
            body: "Dolabındakilerle \(recipe) yapabilirsin 🍲",
            at: fire
        )
    }

    private func weeklyMenu(after date: Date) -> EngagementNotification? {
        var components = DateComponents()
        components.weekday = weeklyMenuWeekday
        components.hour = weeklyMenuTime.hour
        components.minute = weeklyMenuTime.minute
        guard let fire = calendar.nextDate(after: date, matching: components, matchingPolicy: .nextTime) else {
            return nil
        }
        return make(
            .weeklyMenu,
            title: "Haftalık menünü hazırlayalım mı?",
            body: "Beş dakikada haftayı planla, her akşam \"ne yesem\" derdi bitsin 🗓️",
            at: fire
        )
    }

    private func reengagement(after lastOpenedAt: Date, recipe: String?) -> EngagementNotification? {
        guard let target = calendar.date(byAdding: .day, value: idleDaysBeforeReengagement, to: lastOpenedAt) else {
            return nil
        }
        let body = recipe.map { "Dolabındakilerle \($0) seni bekliyor. Bir bakalım mı?" }
            ?? "Dolabında neler var, bir bakalım mı? Sana uygun tarifler hazır."
        return make(.reengagement, title: "Mutfak seni özledi 🧡", body: body, at: target)
    }

    // MARK: Helpers

    private func priority(_ kind: EngagementNotificationKind) -> Int {
        switch kind {
        case .reengagement: return 0
        case .weeklyMenu: return 1
        case .dinnerIdea: return 2
        }
    }

    private func time(_ time: (hour: Int, minute: Int), on day: Date) -> Date? {
        calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day)
    }

    private func make(_ kind: EngagementNotificationKind, title: String, body: String, at date: Date) -> EngagementNotification? {
        guard let fire = outsideQuietHours(date) else { return nil }
        return EngagementNotification(
            id: Self.identifierPrefix + kind.rawValue + "." + dayKey(fire),
            kind: kind,
            title: title,
            body: body,
            fireDate: fire
        )
    }

    /// Moves a date inside 22:00–08:00 to the following 08:00.
    public func outsideQuietHours(_ date: Date) -> Date? {
        let hour = calendar.component(.hour, from: date)
        if hour >= quietStartHour {
            guard let next = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date)) else { return nil }
            return calendar.date(bySettingHour: quietEndHour, minute: 0, second: 0, of: next)
        }
        if hour < quietEndHour {
            return calendar.date(bySettingHour: quietEndHour, minute: 0, second: 0, of: date)
        }
        return date
    }

    public func isQuietHour(_ date: Date) -> Bool {
        let hour = calendar.component(.hour, from: date)
        return hour >= quietStartHour || hour < quietEndHour
    }

    private func dayKey(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let year = parts.year ?? 0
        let month = parts.month ?? 0
        let day = parts.day ?? 0
        return "\(year)-\(month < 10 ? "0" : "")\(month)-\(day < 10 ? "0" : "")\(day)"
    }
}
