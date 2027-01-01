import Foundation
import Testing
@testable import NeYesemCore

private let utc = UsageQuota.calendar(timeZone: TimeZone(secondsFromGMT: 0)!)
private let now = utc.date(from: DateComponents(year: 2027, month: 1, day: 10, hour: 12))!

@Suite("Shared vision allowance")
struct UsageVisionPoolTests {
    @Test("Photo scan, receipt scan and dish analysis use one allowance")
    func poolIsShared() {
        let limits = UsageLimits.standard
        let quota = UsageQuota()
            .recording(.photoScan, at: now, calendar: utc)
            .recording(.photoScan, at: now, calendar: utc)
            .recording(.receiptScan, at: now, calendar: utc)
            .recording(.dishAnalysis, at: now, calendar: utc)
        // 4 of the 5 free vision uses are gone, whichever feature asks.
        for feature in UsageLimits.visionPool {
            #expect(quota.remaining(feature, tier: .free, limits: limits, at: now, calendar: utc) == 1)
        }
        let full = quota.recording(.receiptScan, at: now, calendar: utc)
        #expect(!full.canUse(.photoScan, tier: .free, limits: limits, at: now, calendar: utc))
        #expect(!full.canUse(.dishAnalysis, tier: .free, limits: limits, at: now, calendar: utc))
        // Text features are not part of the pool.
        #expect(full.canUse(.chef, tier: .free, limits: limits, at: now, calendar: utc))
    }

    @Test("Pooled features share one limit value")
    func pooledLimitsMatch() {
        for tier in UsageTier.allCases {
            let values = Set(UsageLimits.visionPool.map { UsageLimits.standard.limit(for: $0, tier: tier) })
            #expect(values.count == 1)
        }
    }
}

@Suite("Remote quotas can only lower limits")
struct UsageRemoteQuotaTests {
    @Test("Lower values apply; the vision key sets the whole pool")
    func lowers() {
        let limits = UsageLimits.standard.lowered(byJSON: #"{"free": {"vision": 2, "chef": 1}, "premium": {"vision": 30, "chefChat": 100}}"#)
        for feature in UsageLimits.visionPool {
            #expect(limits.limit(for: feature, tier: .free) == 2)
            #expect(limits.limit(for: feature, tier: .premium) == 30)
        }
        #expect(limits.limit(for: .chef, tier: .free) == 1)
        #expect(limits.limit(for: .chefChat, tier: .premium) == 100)
        #expect(limits.limit(for: .chef, tier: .premium) == 100) // untouched
    }

    @Test("Higher values are ignored: a console typo can never raise costs")
    func neverRaises() {
        let limits = UsageLimits.standard.lowered(byJSON: #"{"premium": {"vision": 5000, "chef": 999999}, "free": {"chefChat": 300}}"#)
        #expect(limits == UsageLimits.standard)
    }

    @Test("Broken JSON, text and negative values never raise a limit", arguments: [
        "", "not json", "[1, 2]", #"{"premium": "lots"}"#, #"{"premium": {"vision": "50"}}"#, #"{"free": {"vision": 2.5}}"#,
    ])
    func ignoresGarbage(json: String) {
        #expect(UsageLimits.standard.lowered(byJSON: json) == UsageLimits.standard)
    }

    @Test("A negative value switches the feature off instead of failing open")
    func negativeIsZero() {
        let limits = UsageLimits.standard.lowered(byJSON: #"{"free": {"chef": -3}}"#)
        #expect(limits.limit(for: .chef, tier: .free) == 0)
    }

    @Test("Legacy single free keys only lower, and the scan key lowers the whole pool")
    func legacyKeys() {
        let raised = UsageLimits.standard.loweringFree(.chef, to: 50)
        #expect(raised.limit(for: .chef, tier: .free) == UsageLimits.standard.limit(for: .chef, tier: .free))
        let lowered = UsageLimits.standard.loweringFree(.photoScan, to: 2)
        for feature in UsageLimits.visionPool {
            #expect(lowered.limit(for: feature, tier: .free) == 2)
        }
    }
}

@Suite("Subscribers never cost more than they pay")
struct UsageEconomicsTests {
    @Test("Using every premium allowance costs no more than the yearly plan brings in per month")
    func premiumWorstCaseIsCovered() {
        let cost = UsageEconomics.worstCaseMonthlyCost(.standard, tier: .premium)
        #expect(cost <= UsageEconomics.yearlyPlanMonthlyProceeds,
                "premium worst case \(cost) $ exceeds yearly proceeds \(UsageEconomics.yearlyPlanMonthlyProceeds) $")
    }

    @Test("A free user's whole allowance stays cheap")
    func freeWorstCaseIsSmall() {
        #expect(UsageEconomics.worstCaseMonthlyCost(.standard, tier: .free) <= 0.2)
    }

    @Test("Every feature has a cost estimate")
    func everyFeaturePriced() {
        for feature in AIFeature.allCases {
            #expect((UsageEconomics.costPerUse[feature] ?? 0) > 0)
        }
    }
}

@Suite("Funded AI allowances")
struct FundedUsageTests {
    @Test("Existing counters survive the change and remote increases cannot reopen free scans")
    func oldCounters() {
        let limits = UsageLimits.funded.lowered(byJSON: #"{"free":{"vision":5,"chefChat":10},"premium":{"chef":100}}"#)
        #expect(limits == UsageLimits.funded)
        let quota = UsageQuota(period: UsagePeriod(containing: now, calendar: utc),
                               counts: [.chefChat: 2, .chef: 1, .photoScan: 6, .receiptScan: 4, .recipeImport: 1, .mealPlan: 1])
        for feature in AIFeature.allCases {
            #expect(quota.canUse(feature, tier: .free, limits: limits, at: now, calendar: utc) == (feature == .dishAnalysis))
        }
        #expect(!quota.canUse(.dishAnalysis, tier: .premium, limits: limits, at: now, calendar: utc))
        #expect(quota.remaining(.chef, tier: .premium, limits: limits, at: now, calendar: utc) == 29)
    }

    @Test("Free features have separate allowances. Premium image features share ten uses.")
    func limits() {
        let limits = UsageLimits.funded
        let expected: [AIFeature: Int] = [.chef: 30, .recipeImport: 6, .mealPlan: 4, .chefChat: 40]
        for feature in AIFeature.allCases {
            #expect(limits.limit(for: feature, tier: .free) == 1)
            let quota = UsageQuota().recording(feature, at: now, calendar: utc)
            for other in AIFeature.allCases {
                #expect(quota.canUse(other, tier: .free, limits: limits, at: now, calendar: utc) == (other != feature))
            }
            #expect(limits.limit(for: feature, tier: .premium) == (expected[feature] ?? 10))
        }
    }
}
