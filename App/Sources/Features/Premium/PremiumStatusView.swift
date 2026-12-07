import NeYesemCore
import StoreKit
import SwiftUI

/// Profile section: current plan, this month's remaining free AI uses, and the next step
/// ("Premium'a geç" opens the paywall, "Aboneliği yönet" opens Apple's manage sheet).
/// Use inside a `Form`/`List`: `PremiumStatusView()`.
struct PremiumStatusView: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(AIClient.self) private var ai
    @State private var isPaywallPresented = false
    @State private var isManagingSubscription = false

    var body: some View {
        Section {
            LabeledContent("Plan") {
                Text(planName)
                    .foregroundStyle(subscriptions.isPremium ? Color.olive : Color.inkSoft)
            }
            .accessibilityIdentifier("premium_plan")

            ForEach(AIFeature.allCases, id: \.self) { feature in
                LabeledContent(feature.premiumTitle) {
                    Text(usageText(for: feature))
                        .monospacedDigit()
                        .foregroundStyle(usageColor(for: feature))
                }
            }

            if subscriptions.isPremium {
                Button("Aboneliği yönet") { isManagingSubscription = true }
                    .accessibilityIdentifier("premium_manage")
            } else {
                Button("Premium'a geç") { isPaywallPresented = true }
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.tomato)
                    .accessibilityIdentifier("premium_upgrade")
            }
        } header: {
            // Presentations hang off the header: modifiers on a Section would be copied to every row.
            Text("Premium")
                .sheet(isPresented: $isPaywallPresented) {
                    PaywallView()
                }
                .manageSubscriptionsSheet(isPresented: $isManagingSubscription)
                .onChange(of: isManagingSubscription) { _, isPresented in
                    // Cancellations/plan changes made in the sheet: refresh right away.
                    if !isPresented {
                        Task { await subscriptions.refreshEntitlements() }
                    }
                }
        } footer: {
            Text(footerText)
        }
    }

    private var planName: String {
        guard subscriptions.isPremium else { return "Ücretsiz" }
        guard let product = subscriptions.activeProduct else { return "Premium" }
        return "Premium · \(product.planTitle)"
    }

    private func usageText(for feature: AIFeature) -> String {
        guard let remaining = ai.remainingUses(feature) else { return "Sınırsız" }
        let limit = UsageLimits.standard.limit(for: feature, tier: .free)
        return "\(remaining)/\(limit) kaldı"
    }

    private func usageColor(for feature: AIFeature) -> Color {
        guard let remaining = ai.remainingUses(feature) else { return .olive }
        return remaining == 0 ? .tomato : .inkSoft
    }

    private var footerText: String {
        if subscriptions.isPremium {
            let fairUse = "Adil kullanım: her biri için ayda \(UsageLimits.standard.limit(for: .chef, tier: .premium))."
            guard let end = subscriptions.currentPeriodEnd else { return fairUse }
            let date = end.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "tr_TR")))
            return "Mevcut dönem \(date) tarihinde biter; iptal etmediysen otomatik yenilenir. \(fairUse)"
        }
        return "Ücretsiz AI hakların her ayın başında yenilenir. Premium'da sınır yok."
    }
}
