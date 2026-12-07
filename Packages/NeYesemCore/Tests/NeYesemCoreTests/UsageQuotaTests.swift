import Foundation
import Testing
@testable import NeYesemCore

private let utc = UsageQuota.calendar(timeZone: TimeZone(secondsFromGMT: 0)!)
/// Fixed UTC+3 (Türkiye) without relying on tz database names.
private let istanbul = UsageQuota.calendar(timeZone: TimeZone(secondsFromGMT: 3 * 3600)!)

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
    utc.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

private func record(_ feature: AIFeature, times: Int, at when: Date, into quota: UsageQuota = UsageQuota()) -> UsageQuota {
    (0..<times).reduce(quota) { current, _ in current.recording(feature, at: when, calendar: utc) }
}

struct UsageLimitsTests {
    @Test func standardLimits() {
        let limits = UsageLimits.standard
        #expect(limits.limit(for: .photoScan, tier: .free) == 5)
        #expect(limits.limit(for: .chef, tier: .free) == 5)
        #expect(limits.limit(for: .photoScan, tier: .premium) == 200)
        #expect(limits.limit(for: .chef, tier: .premium) == 200)
    }

    @Test func missingFeatureFailsClosed() {
        let limits = UsageLimits(free: [.chef: 3], premium: [:])
        #expect(limits.limit(for: .photoScan, tier: .free) == 0)
        #expect(limits.limit(for: .chef, tier: .premium) == 0)
    }

    @Test func negativeLimitClampsToZero() {
        let limits = UsageLimits(free: [.chef: -4], premium: [.chef: 10])
        #expect(limits.limit(for: .chef, tier: .free) == 0)
    }
}

struct UsagePeriodTests {
    @Test func monthFromDate() {
        #expect(UsagePeriod(containing: date(2026, 12, 7), calendar: utc) == UsagePeriod(year: 2026, month: 12))
    }

    @Test func timeZoneDecidesBoundary() {
        // 22:30 UTC on 31 Jan is already 1 Feb 01:30 in UTC+3.
        let instant = date(2026, 1, 31, 22, 30)
        #expect(UsagePeriod(containing: instant, calendar: utc) == UsagePeriod(year: 2026, month: 1))
        #expect(UsagePeriod(containing: instant, calendar: istanbul) == UsagePeriod(year: 2026, month: 2))
    }
}

struct UsageQuotaTests {
    private let limits = UsageLimits.standard
    private let now = date(2026, 12, 7)

    @Test func emptyQuotaHasFullAllowance() {
        let quota = UsageQuota()
        #expect(quota.period == nil)
        #expect(quota.used(.photoScan, at: now, calendar: utc) == 0)
        #expect(quota.remaining(.photoScan, tier: .free, limits: limits, at: now, calendar: utc) == 5)
        #expect(quota.canUse(.chef, tier: .free, limits: limits, at: now, calendar: utc))
    }

    @Test func recordingCountsPerFeature() {
        let quota = record(.photoScan, times: 2, at: now).recording(.chef, at: now, calendar: utc)
        #expect(quota.used(.photoScan, at: now, calendar: utc) == 2)
        #expect(quota.used(.chef, at: now, calendar: utc) == 1)
        #expect(quota.remaining(.photoScan, tier: .free, limits: limits, at: now, calendar: utc) == 3)
        #expect(quota.remaining(.chef, tier: .free, limits: limits, at: now, calendar: utc) == 4)
        #expect(quota.period == UsagePeriod(year: 2026, month: 12))
    }

    @Test func recordingIsImmutable() {
        let original = UsageQuota()
        let updated = original.recording(.chef, at: now, calendar: utc)
        #expect(original.used(.chef, at: now, calendar: utc) == 0)
        #expect(updated.used(.chef, at: now, calendar: utc) == 1)
        #expect(original != updated)
    }

    @Test func freeLimitBlocksAfterFiveUses() {
        let four = record(.photoScan, times: 4, at: now)
        #expect(four.canUse(.photoScan, tier: .free, limits: limits, at: now, calendar: utc))
        let five = four.recording(.photoScan, at: now, calendar: utc)
        #expect(!five.canUse(.photoScan, tier: .free, limits: limits, at: now, calendar: utc))
        #expect(five.remaining(.photoScan, tier: .free, limits: limits, at: now, calendar: utc) == 0)
        // The other feature is unaffected.
        #expect(five.canUse(.chef, tier: .free, limits: limits, at: now, calendar: utc))
    }

    @Test func premiumHasFairUseCap() {
        let used = record(.chef, times: 199, at: now)
        #expect(used.canUse(.chef, tier: .premium, limits: limits, at: now, calendar: utc))
        #expect(!used.canUse(.chef, tier: .free, limits: limits, at: now, calendar: utc))
        let capped = used.recording(.chef, at: now, calendar: utc)
        #expect(!capped.canUse(.chef, tier: .premium, limits: limits, at: now, calendar: utc))
    }

    @Test func remainingNeverNegative() {
        let quota = record(.chef, times: 8, at: now)
        #expect(quota.remaining(.chef, tier: .free, limits: limits, at: now, calendar: utc) == 0)
    }

    @Test func newMonthResetsAllowance() {
        let december = record(.photoScan, times: 5, at: now).recording(.chef, at: now, calendar: utc)
        let january = date(2027, 1, 1, 0, 5)
        #expect(december.used(.photoScan, at: january, calendar: utc) == 0)
        #expect(december.canUse(.photoScan, tier: .free, limits: limits, at: january, calendar: utc))

        let rolled = december.recording(.photoScan, at: january, calendar: utc)
        #expect(rolled.period == UsagePeriod(year: 2027, month: 1))
        #expect(rolled.used(.photoScan, at: january, calendar: utc) == 1)
        // Old counts for other features are dropped, not carried over.
        #expect(rolled.used(.chef, at: january, calendar: utc) == 0)
    }

    @Test func sameMonthNextYearIsANewPeriod() {
        let quota = record(.chef, times: 5, at: now)
        #expect(quota.used(.chef, at: date(2027, 12, 7), calendar: utc) == 0)
    }

    @Test func rolloverFollowsInjectedTimeZone() {
        let lateJanuary = date(2026, 1, 31, 20, 0) // 23:00 in UTC+3
        let quota = (0..<5).reduce(UsageQuota()) { current, _ in
            current.recording(.photoScan, at: lateJanuary, calendar: istanbul)
        }
        let afterMidnightLocal = date(2026, 1, 31, 21, 30) // 00:30 on 1 Feb in UTC+3
        #expect(!quota.canUse(.photoScan, tier: .free, limits: limits, at: lateJanuary, calendar: istanbul))
        #expect(quota.canUse(.photoScan, tier: .free, limits: limits, at: afterMidnightLocal, calendar: istanbul))
        // In UTC it is still January, so the allowance is still used up.
        #expect(!quota.canUse(.photoScan, tier: .free, limits: limits, at: afterMidnightLocal, calendar: utc))
    }

    @Test func codableRoundTrip() throws {
        let quota = record(.photoScan, times: 3, at: now).recording(.chef, at: now, calendar: utc)
        let data = try JSONEncoder().encode(quota)
        let decoded = try JSONDecoder().decode(UsageQuota.self, from: data)
        #expect(decoded == quota)
        #expect(decoded.used(.photoScan, at: now, calendar: utc) == 3)

        let json = try #require(String(data: data, encoding: .utf8))
        #expect(json.contains("\"photoScan\""))
    }

    @Test func decodesEmptyQuota() throws {
        let data = try JSONEncoder().encode(UsageQuota())
        let decoded = try JSONDecoder().decode(UsageQuota.self, from: data)
        #expect(decoded == UsageQuota())
    }

    @Test func explicitInitClampsNegativeCounts() {
        let quota = UsageQuota(period: UsagePeriod(year: 2026, month: 12), counts: [.chef: -3, .photoScan: 2])
        #expect(quota.used(.chef, at: now, calendar: utc) == 0)
        #expect(quota.used(.photoScan, at: now, calendar: utc) == 2)
    }
}
