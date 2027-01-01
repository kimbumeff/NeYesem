import Foundation

// Monthly AI usage accounting. Pure values: the app persists `UsageQuota` and asks it
// whether a feature may be used. Client-side counting is a soft gate (see UsageTracker).

/// Which allowance applies to the user.
public enum UsageTier: String, Codable, CaseIterable, Sendable {
    case free
    case premium
}

/// Monthly limits per feature and tier. A feature missing from a table has a limit of 0
/// (fail closed). Premium photo scan, receipt scan and dish analysis share one monthly allowance
/// (`visionPool`): each of them stores the pool's limit, and their uses are added up.
public struct UsageLimits: Equatable, Sendable {
    private let free: [AIFeature: Int]
    private let premium: [AIFeature: Int]

    private let separateFreeScans: Bool

    public init(free: [AIFeature: Int], premium: [AIFeature: Int], separateFreeScans: Bool = false) {
        self.separateFreeScans = separateFreeScans
        self.free = free
        self.premium = premium
    }

    /// Features that use the vision model (the most expensive requests) and share one allowance.
    public static let visionPool: Set<AIFeature> = [.photoScan, .receiptScan, .dishAnalysis]

    /// The features whose uses count against `feature`'s limit (itself, or the whole vision pool).
    public func pool(of feature: AIFeature, tier: UsageTier = .premium) -> Set<AIFeature> {
        if tier == .free && separateFreeScans { return [feature] }
        return Self.visionPool.contains(feature) ? Self.visionPool : [feature]
    }

    public func limit(for feature: AIFeature, tier: UsageTier) -> Int {
        let table = tier == .premium ? premium : free
        return max(0, table[feature] ?? 0)
    }

    /// Historical limits retained for legacy fixtures and comparisons.
    /// Current app limits come from funded, with optional further reductions.
    public static let standard = UsageLimits(
        free: [.photoScan: 5, .receiptScan: 5, .dishAnalysis: 5, .chef: 3, .recipeImport: 3, .mealPlan: 1, .chefChat: 10],
        premium: [.photoScan: 35, .receiptScan: 35, .dishAnalysis: 35, .chef: 100, .recipeImport: 30, .mealPlan: 8, .chefChat: 120]
    )

    /// Monthly ceilings mirrored by firebase/ai-proxy/funding.js.
    /// No ad credits are issued without reconciled revenue.
    public static let funded = UsageLimits(
        free: [.photoScan: 1, .receiptScan: 1, .dishAnalysis: 1, .chef: 1, .recipeImport: 1, .mealPlan: 1, .chefChat: 1],
        premium: [.photoScan: 10, .receiptScan: 10, .dishAnalysis: 10, .chef: 30, .recipeImport: 6, .mealPlan: 4, .chefChat: 40],
        separateFreeScans: true
    )

    /// Remote Config keys for `lowered(byJSON:)`; "vision" sets the shared vision pool.
    static let remoteKeys: [String: [AIFeature]] = [
        "vision": [.photoScan, .receiptScan, .dishAnalysis],
        "chef": [.chef],
        "recipeImport": [.recipeImport],
        "mealPlan": [.mealPlan],
        "chefChat": [.chefChat],
    ]

    /// These limits with values from Remote Config (`ai_quotas_json`), e.g.
    /// `{"free": {"vision": 3, "chef": 2}, "premium": {"vision": 30}}`. A value can only lower a
    /// limit (clamped to 0...current), so a console typo can never make subscribers cost money.
    /// Unknown keys, non-numbers and broken JSON are ignored (the current limit stays).
    public func lowered(byJSON json: String) -> UsageLimits {
        let trimmed = json.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let data = trimmed.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return self }
        return UsageLimits(
            free: Self.apply(object["free"], to: free),
            premium: Self.apply(object["premium"], to: premium),
            separateFreeScans: separateFreeScans
        )
    }

    /// `table` with each known key lowered to its remote value; the result keeps every feature.
    private static func apply(_ section: Any?, to table: [AIFeature: Int]) -> [AIFeature: Int] {
        var result = Dictionary(uniqueKeysWithValues: AIFeature.allCases.map { ($0, max(0, table[$0] ?? 0)) })
        guard let values = section as? [String: Any] else { return result }
        for (key, features) in remoteKeys {
            guard let requested = wholeNumber(values[key]).map({ max(0, $0) }) else { continue }
            for feature in features {
                result[feature] = min(result[feature] ?? 0, requested)
            }
        }
        return result
    }

    /// An integer from a JSON value (Int, or a Double with no fraction); text is ignored. Even a
    /// stray boolean can only lower a limit (to 0 or 1), never raise it.
    private static func wholeNumber(_ value: Any?) -> Int? {
        if let int = value as? Int { return int }
        if let double = value as? Double, double.rounded() == double, abs(double) < 1_000_000 { return Int(double) }
        return nil
    }

    /// Lowers one free limit (legacy `free_chef_per_month` / `free_scan_per_month` keys).
    public func loweringFree(_ feature: AIFeature, to value: Int) -> UsageLimits {
        var table = Dictionary(uniqueKeysWithValues: AIFeature.allCases.map { ($0, limit(for: $0, tier: .free)) })
        for member in pool(of: feature) {
            table[member] = min(table[member] ?? 0, max(0, value))
        }
        let premiumTable = Dictionary(uniqueKeysWithValues: AIFeature.allCases.map { ($0, limit(for: $0, tier: .premium)) })
        return UsageLimits(free: table, premium: premiumTable, separateFreeScans: separateFreeScans)
    }
}

/// Worst-case AI cost per subscriber, in US dollars, against what a subscription brings in.
/// Estimates from the Gemini price list (vision model at its 2027 price, plus thinking tokens);
/// tests keep `standard` premium limits within the yearly plan's monthly proceeds.
public enum UsageEconomics {
    /// Estimated cost of one request per feature.
    public static let costPerUse: [AIFeature: Double] = [
        .photoScan: 0.02, .receiptScan: 0.02, .dishAnalysis: 0.02,
        .chef: 0.004, .recipeImport: 0.004, .mealPlan: 0.005, .chefChat: 0.001,
    ]

    /// Monthly proceeds of the yearly plan in its cheapest market: $19,99 a year in the US is
    /// $16,99 after Apple's 15% = $1,42 a month (₺1.199,99 in Türkiye and €22,99 in the EU bring
    /// in a little more).
    public static let yearlyPlanMonthlyProceeds = 1.42

    /// Cost if every allowance of `tier` is used up in one month (pooled features counted once).
    public static func worstCaseMonthlyCost(_ limits: UsageLimits, tier: UsageTier) -> Double {
        var cost = 0.0
        var counted: Set<AIFeature> = []
        for feature in AIFeature.allCases where !counted.contains(feature) {
            let pool = limits.pool(of: feature)
            counted.formUnion(pool)
            let mostExpensive = pool.map { costPerUse[$0] ?? 0 }.max() ?? 0
            cost += Double(limits.limit(for: feature, tier: tier)) * mostExpensive
        }
        return cost
    }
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

    /// Uses counted against `feature`'s limit: its own, or the whole vision pool's.
    public func usedInPool(_ feature: AIFeature, tier: UsageTier = .premium, limits: UsageLimits, at date: Date, calendar: Calendar) -> Int {
        limits.pool(of: feature, tier: tier).reduce(0) { $0 + used($1, at: date, calendar: calendar) }
    }

    public func remaining(
        _ feature: AIFeature,
        tier: UsageTier,
        limits: UsageLimits,
        at date: Date,
        calendar: Calendar
    ) -> Int {
        max(0, limits.limit(for: feature, tier: tier) - usedInPool(feature, tier: tier, limits: limits, at: date, calendar: calendar))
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
