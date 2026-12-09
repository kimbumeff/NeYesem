import Foundation

// Monthly AI usage accounting. Pure values: the app persists `UsageQuota` and asks it
// whether a feature may be used. Client-side counting is a soft gate (see UsageTracker).

/// Which allowance applies to the user.
public enum UsageTier: String, Codable, CaseIterable, Sendable {
    case free
    case premium
}

/// Monthly limits per feature and tier. A feature missing from a table has a limit of 0
/// (fail closed).
public struct UsageLimits: Equatable, Sendable {
    private let free: [AIFeature: Int]
    private let premium: [AIFeature: Int]

    public init(free: [AIFeature: Int], premium: [AIFeature: Int]) {
        self.free = free
        self.premium = premium
    }

    public func limit(for feature: AIFeature, tier: UsageTier) -> Int {
        let table = tier == .premium ? premium : free
        return max(0, table[feature] ?? 0)
    }

    /// Free: 5 photo scans + 5 AI Chef recipes per calendar month, so everyone can try AI.
    /// Premium: "unlimited" in the UI, with a fair-use cap of 200 each to protect the
    /// shared Gemini quota.
    public static let standard = UsageLimits(
        free: [.photoScan: 5, .chef: 5, .receiptScan: 5, .recipeImport: 10, .mealPlan: 2, .chefChat: 20, .dishAnalysis: 5],
        premium: [.photoScan: 200, .chef: 200, .receiptScan: 200, .recipeImport: 300, .mealPlan: 60, .chefChat: 1000, .dishAnalysis: 200]
    )
}

/// A calendar month, e.g. 2026-12.
public struct UsagePeriod: Codable, Hashable, Sendable {
    public let year: Int
    public let month: Int

    public init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    /// The month containing `date` in `calendar` (its time zone decides the boundary).
    public init(containing date: Date, calendar: Calendar) {
        let components = calendar.dateComponents([.year, .month], from: date)
        self.init(year: components.year ?? 0, month: components.month ?? 0)
    }
}

/// Uses per AI feature within one calendar month. Counts from an older month are treated
/// as zero and dropped on the next `recording`.
public struct UsageQuota: Codable, Equatable, Sendable {
    /// The month the counts belong to; `nil` before the first use.
    public let period: UsagePeriod?
    /// Keyed by `AIFeature.rawValue` so the JSON stays a plain object.
    private let counts: [String: Int]

    public init() {
        self.period = nil
        self.counts = [:]
    }

    public init(period: UsagePeriod, counts: [AIFeature: Int]) {
        self.period = period
        self.counts = Dictionary(uniqueKeysWithValues: counts.map { ($0.key.rawValue, max(0, $0.value)) })
    }

    /// Gregorian calendar with an explicit time zone, independent of the user's calendar setting.
    public static func calendar(timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    /// Uses of `feature` in the month containing `date`.
    public func used(_ feature: AIFeature, at date: Date, calendar: Calendar) -> Int {
        guard period == UsagePeriod(containing: date, calendar: calendar) else { return 0 }
        return max(0, counts[feature.rawValue] ?? 0)
    }

    public func remaining(
        _ feature: AIFeature,
        tier: UsageTier,
        limits: UsageLimits,
        at date: Date,
        calendar: Calendar
    ) -> Int {
        max(0, limits.limit(for: feature, tier: tier) - used(feature, at: date, calendar: calendar))
    }

    public func canUse(
        _ feature: AIFeature,
        tier: UsageTier,
        limits: UsageLimits,
        at date: Date,
        calendar: Calendar
    ) -> Bool {
        remaining(feature, tier: tier, limits: limits, at: date, calendar: calendar) > 0
    }

    /// A new quota with one more use of `feature`. A new month starts from zero for every feature.
    public func recording(_ feature: AIFeature, at date: Date, calendar: Calendar) -> UsageQuota {
        let current = UsagePeriod(containing: date, calendar: calendar)
        let base = period == current ? counts : [:]
        let previous = max(0, base[feature.rawValue] ?? 0)
        var updated = base
        updated[feature.rawValue] = previous == Int.max ? previous : previous + 1
        return UsageQuota(period: current, rawCounts: updated)
    }

    private init(period: UsagePeriod, rawCounts: [String: Int]) {
        self.period = period
        self.counts = rawCounts
    }
}

// MARK: - Daily cost brake

/// Device-wide count of AI requests per calendar day, for the remote emergency cap
/// (`ai_daily_cap`). A cap of 0 or less means no cap.
public struct DailyAIBudget: Codable, Equatable, Sendable {
    /// "yyyy-MM-dd" of the counted day.
    public let day: String
    public let used: Int

    public init(day: String = "", used: Int = 0) {
        self.day = day
        self.used = used
    }

    public static func dayKey(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Requests counted today (a new day starts from zero).
    public func usedToday(at date: Date, calendar: Calendar) -> Int {
        day == Self.dayKey(date, calendar: calendar) ? used : 0
    }

    public func allows(cap: Int, at date: Date, calendar: Calendar) -> Bool {
        cap <= 0 || usedToday(at: date, calendar: calendar) < cap
    }

    public func recording(at date: Date, calendar: Calendar) -> DailyAIBudget {
        DailyAIBudget(day: Self.dayKey(date, calendar: calendar), used: usedToday(at: date, calendar: calendar) + 1)
    }
}
