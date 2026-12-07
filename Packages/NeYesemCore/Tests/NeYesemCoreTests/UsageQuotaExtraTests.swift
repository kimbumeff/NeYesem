import Foundation
import Testing
@testable import NeYesemCore

// Extra UsageQuota cases: every AI feature has a positive allowance, counters saturate,
// and older periods never leak into the current month.

@Suite("UsageQuota – extra cases")
struct UsageQuotaExtraTests {
    private let calendar = UsageQuota.calendar(timeZone: TimeZone(secondsFromGMT: 3 * 3600)!)

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    @Test("Every AI feature can be used on both tiers, premium allows more", arguments: AIFeature.allCases)
    func everyFeatureHasAllowance(feature: AIFeature) {
        let free = UsageLimits.standard.limit(for: feature, tier: .free)
        let premium = UsageLimits.standard.limit(for: feature, tier: .premium)
        #expect(free > 0)
        #expect(premium > free)
    }

    @Test("The counter saturates instead of overflowing")
    func saturates() {
        let now = date(2026, 12, 8)
        let quota = UsageQuota(period: UsagePeriod(containing: now, calendar: calendar), counts: [.chef: Int.max])
        let next = quota.recording(.chef, at: now, calendar: calendar)
        #expect(next.used(.chef, at: now, calendar: calendar) == Int.max)
        #expect(!next.canUse(.chef, tier: .premium, limits: .standard, at: now, calendar: calendar))
    }

    @Test("Counts from an older month read as zero and are dropped on the next use")
    func olderMonth() {
        let november = date(2026, 11, 30)
        let december = date(2026, 12, 1)
        let old = UsageQuota(period: UsagePeriod(containing: november, calendar: calendar),
                             counts: [.photoScan: 5, .chef: 3])
        #expect(old.used(.photoScan, at: december, calendar: calendar) == 0)
        #expect(old.canUse(.photoScan, tier: .free, limits: .standard, at: december, calendar: calendar))

        let fresh = old.recording(.chef, at: december, calendar: calendar)
        #expect(fresh.period == UsagePeriod(year: 2026, month: 12))
        #expect(fresh.used(.chef, at: december, calendar: calendar) == 1)
        #expect(fresh.used(.photoScan, at: december, calendar: calendar) == 0)
    }

    @Test("Features are counted independently")
    func independentFeatures() {
        let now = date(2026, 12, 8)
        let quota = UsageQuota()
            .recording(.mealPlan, at: now, calendar: calendar)
            .recording(.mealPlan, at: now, calendar: calendar)
            .recording(.chefChat, at: now, calendar: calendar)
        #expect(quota.used(.mealPlan, at: now, calendar: calendar) == 2)
        #expect(quota.used(.chefChat, at: now, calendar: calendar) == 1)
        #expect(quota.remaining(.mealPlan, tier: .free, limits: .standard, at: now, calendar: calendar) == 0)
        #expect(!quota.canUse(.mealPlan, tier: .free, limits: .standard, at: now, calendar: calendar))
        #expect(quota.canUse(.mealPlan, tier: .premium, limits: .standard, at: now, calendar: calendar))
    }
}
