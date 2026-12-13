import Foundation
import StoreKit

// Free-trial helpers and the price copy shared by both paywall layouts. Every number comes
// from StoreKit (`Product.displayPrice`, the introductory offer), never from code.

extension Product {
    /// The introductory offer when it is a free trial; `nil` for paid intro offers or none.
    /// Eligibility is per Apple ID: ask `SubscriptionStore.freeTrial(for:)` before showing it.
    var freeTrialOffer: Product.SubscriptionOffer? {
        guard let offer = subscription?.introductoryOffer, offer.paymentMode == .freeTrial else { return nil }
        return offer
    }
}

extension Product.SubscriptionOffer {
    /// Total length of the offer in Turkish: "7 gün", "1 ay". Weeks are shown in days
    /// ("7 gün ücretsiz dene" reads better than "1 hafta").
    var durationText: String {
        let count = max(periodCount, 1)
        let value: Int = period.value * count
        switch period.unit {
        case .day: return String(appLocalized: "\(value) gün")
        case .week: return String(appLocalized: "\(value * 7) gün")
        case .month: return String(appLocalized: "\(value) ay")
        case .year: return String(appLocalized: "\(value) yıl")
        @unknown default: return String(appLocalized: "\(value) dönem")
        }
    }
}

/// Paywall strings that depend on the selected product and trial (App Review 3.1.2: price,
/// period, free-trial length and auto-renewal must be clear next to the purchase button).
enum PaywallCopy {
    /// Main button title: "7 gün ücretsiz dene" when a trial is redeemable, else the price.
    static func purchaseTitle(for product: Product?, trial: Product.SubscriptionOffer?) -> String {
        guard let product else { return String(appLocalized: "Premium'a geç") }
        if let trial {
            return String(appLocalized: "\(trial.durationText) ücretsiz dene")
        }
        return String(appLocalized: "Premium'a geç · \(product.displayPrice)\(product.periodSuffix)")
    }

    /// Plain-language price, period and renewal line shown right under the button.
    static func priceDisclosure(for product: Product, trial: Product.SubscriptionOffer?) -> String {
        let price = "\(product.displayPrice)\(product.periodSuffix)"
        if let trial {
            return String(appLocalized: "\(trial.durationText) ücretsiz, sonra \(price). Deneme bitmeden en az 24 saat önce iptal etmezsen abonelik başlar ve aynı fiyatla otomatik yenilenir. İstediğin zaman iptal et.")
        }
        return String(appLocalized: "\(price), otomatik yenilenir. İstediğin zaman App Store ayarlarından iptal et.")
    }

    /// Small tag on a plan card: "7 gün ücretsiz deneme".
    static func trialTag(_ trial: Product.SubscriptionOffer?) -> String? {
        trial.map { offer in String(appLocalized: "\(offer.durationText) ücretsiz deneme") }
    }

    /// "En avantajlı" (with the real saving when the monthly plan loaded too) on the yearly plan only.
    static func badge(for product: Product, among products: [Product]) -> String? {
        guard product.id == PremiumConfig.yearlyProductID else { return nil }
        let monthly = products.first { $0.id == PremiumConfig.monthlyProductID }
        guard let saving: Int = monthly.flatMap({ product.savingPercent(comparedToMonthly: $0) }) else { return String(appLocalized: "En avantajlı") }
        return String(appLocalized: "En avantajlı · %\(saving) tasarruf")
    }

    /// The yearly plan is preselected when it exists (it is the better deal), else the first one.
    static func defaultProductID(in ids: [String]) -> String? {
        ids.contains(PremiumConfig.yearlyProductID) ? PremiumConfig.yearlyProductID : ids.first
    }
}
