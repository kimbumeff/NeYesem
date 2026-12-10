import Foundation

/// Device-only pantry habits (roadmap #59, #62): how often each product was bought through the
/// shopping list, and per month how many pantry items were used up or went off. Value type;
/// every `recording…` call returns a new copy. Never synced.
public struct PantryHabits: Codable, Equatable, Sendable {
    public struct Purchase: Codable, Equatable, Sendable {
        public let displayName: String
        public let count: Int
    }

    public struct MonthOutcome: Codable, Equatable, Sendable {
        public let usedUp: Int
        public let wasted: Int

        public init(usedUp: Int = 0, wasted: Int = 0) {
            self.usedUp = usedUp
            self.wasted = wasted
        }
    }

    /// Normalized name → purchases.
    public let purchases: [String: Purchase]
    /// "yyyy-MM" → outcome.
    public let months: [String: MonthOutcome]

    public init(purchases: [String: Purchase] = [:], months: [String: MonthOutcome] = [:]) {
        self.purchases = purchases
        self.months = months
    }

    public static let empty = PantryHabits()

    public static func monthKey(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
    }

    /// Counts one purchase per item (name normalized, last display name kept).
    public func recordingPurchases(_ items: [(normalizedName: String, displayName: String)]) -> PantryHabits {
        var next = purchases
        for item in items where !item.normalizedName.isEmpty {
            let count = (next[item.normalizedName]?.count ?? 0) + 1
            next[item.normalizedName] = Purchase(displayName: item.displayName, count: count)
        }
        return PantryHabits(purchases: next, months: months)
    }

    public func recordingUsedUp(_ count: Int, at date: Date, calendar: Calendar) -> PantryHabits {
        updatingMonth(at: date, calendar: calendar) { MonthOutcome(usedUp: $0.usedUp + max(0, count), wasted: $0.wasted) }
    }

    public func recordingWasted(_ count: Int, at date: Date, calendar: Calendar) -> PantryHabits {
        updatingMonth(at: date, calendar: calendar) { MonthOutcome(usedUp: $0.usedUp, wasted: $0.wasted + max(0, count)) }
    }

    /// Undo of a removal that was counted as wasted; never goes below zero.
    public func removingWasted(_ count: Int, at date: Date, calendar: Calendar) -> PantryHabits {
        updatingMonth(at: date, calendar: calendar) { MonthOutcome(usedUp: $0.usedUp, wasted: max(0, $0.wasted - max(0, count))) }
    }

    public func outcome(at date: Date, calendar: Calendar) -> MonthOutcome {
        months[Self.monthKey(date, calendar: calendar)] ?? MonthOutcome()
    }

    /// Products bought at least `minimumCount` times, most often first, minus the ones given
    /// (already on the list or in the pantry).
    public func frequentPurchases(excluding names: Set<String>, minimumCount: Int = 2, limit: Int = 6) -> [Purchase] {
        purchases
            .filter { !names.contains($0.key) && $0.value.count >= minimumCount }
            .sorted { lhs, rhs in
                lhs.value.count != rhs.value.count
                    ? lhs.value.count > rhs.value.count
                    : TurkishCollation.areInIncreasingOrder(lhs.value.displayName, rhs.value.displayName)
            }
            .prefix(max(0, limit))
            .map(\.value)
    }

    private func updatingMonth(at date: Date, calendar: Calendar, _ change: (MonthOutcome) -> MonthOutcome) -> PantryHabits {
        let key = Self.monthKey(date, calendar: calendar)
        var next = months
        next[key] = change(next[key] ?? MonthOutcome())
        return PantryHabits(purchases: purchases, months: next)
    }
}
