import NeYesemCore
import StoreKit
import SwiftUI

/// Profile section (profile.md ②): current plan, this month's remaining free AI uses as a
/// typographic table (Archivo numerals, no icons or meters), and the next step ("Premium'a geç"
/// text action opens the paywall, "Aboneliği yönet" opens Apple's sheet).
/// Use inside a `Form`/`List`: `PremiumStatusView()`.
struct PremiumStatusView: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(AIClient.self) private var ai
    @State private var isPaywallPresented = false
    @State private var isManagingSubscription = false

    var body: some View {
        Section {
            LabeledContent("Plan") {
                Text(verbatim: planName)
                    .typeStyle(subscriptions.isPremium ? .rowTitle : .body)
                    .foregroundStyle(subscriptions.isPremium ? Color.olive : Color.inkSoft)
            }
            .accessibilityIdentifier("premium_plan")
            // Presentations hang off this row: it exists in both states, so a purchase made in
            // the paywall (which swaps the upgrade card for "Aboneliği yönet") keeps the sheet up
            // to show "Premium açık". Not on the section header: a grouped list drops the header
            // once it scrolls away (iPad form sheet) and a sheet on it cannot present.
            .sheet(isPresented: $isPaywallPresented) {
                PaywallView(source: "profile")
            }
            .manageSubscriptionsSheet(isPresented: $isManagingSubscription)
            .onChange(of: isManagingSubscription) { _, isPresented in
                // Cancellations/plan changes made in the sheet: refresh right away.
                if !isPresented {
                    Task { await subscriptions.refreshEntitlements() }
                }
            }

            ForEach(AIFeature.allCases, id: \.self) { feature in
                UsageMeterRow(
                    feature: feature,
                    remaining: ai.remainingUses(feature),
                    freeLimit: UsageLimits.standard.limit(for: feature, tier: .free)
                )
            }

            if subscriptions.isPremium {
                Button("Aboneliği yönet") { isManagingSubscription = true }
                    .buttonStyle(TextButtonStyle())
                    .accessibilityIdentifier("premium_manage")
            } else {
                PremiumUpgradeCard(isComingSoon: isComingSoon) { isPaywallPresented = true }
                    .accessibilityIdentifier("premium_upgrade")
            }
        } header: {
            ProfileSectionHead(title: String(appLocalized: "Premium"))
        } footer: {
            Text(footerText)
        }
    }

    /// Products did not load: the paywall will say "çok yakında", so the card does too.
    private var isComingSoon: Bool {
        subscriptions.isEnabled && subscriptions.productsState == .failed
    }

    private var planName: String {
        guard subscriptions.isPremium else { return String(appLocalized: "Ücretsiz") }
        guard let product = subscriptions.activeProduct else { return String(appLocalized: "Premium") }
        return String(appLocalized: "Premium · \(product.planTitle)")
    }

    private var footerText: String {
        if subscriptions.isPremium {
            let fairUse: String = String(appLocalized: "Adil kullanım: her biri için ayda \(UsageLimits.standard.limit(for: .chef, tier: .premium)).")
            guard let end = subscriptions.currentPeriodEnd else { return fairUse }
            let date: String = end.formatted(.dateTime.day().month(.wide).year().locale(AppLocale.locale))
            return String(appLocalized: "Mevcut dönem \(date) tarihinde biter; iptal etmediysen otomatik yenilenir. \(fairUse)")
        }
        return String(appLocalized: "Ücretsiz AI hakların her ayın başında yenilenir. Premium'da sınırlar çok daha geniş.")
    }
}

/// "AI Şef ········ 2/3 kaldı": name in `body`, value in Archivo numerals; the premium fair-use
/// cap ("ayda 200") for premium (`remaining == nil`). Coral only when the quota is used up.
private struct UsageMeterRow: View {
    let feature: AIFeature
    let remaining: Int?
    let freeLimit: Int

    var body: some View {
        AdaptiveStack(verticalAlignment: .firstTextBaseline, spacing: Space.s2) {
            Text(verbatim: feature.premiumTitle)
                .typeStyle(.body)
                .foregroundStyle(Color.ink)
            Spacer(minLength: Space.s2)
            Text(verbatim: valueText)
                .typeStyle(.numeralS)
                .foregroundStyle(valueColor)
        }
        .accessibilityElement(children: .combine)
    }

    private var valueText: String {
        guard let remaining else {
            let premiumLimit: Int = UsageLimits.standard.limit(for: feature, tier: .premium)
            return String(appLocalized: "ayda \(premiumLimit)")
        }
        return String(appLocalized: "\(remaining)/\(freeLimit) kaldı")
    }

    private var valueColor: Color {
        guard let remaining else { return .olive }
        return remaining == 0 ? .accent : .inkSoft
    }
}

/// "Premium'a geç →" text action (SecondaryAction in profile.md), with a one-line hint.
private struct PremiumUpgradeCard: View {
    let isComingSoon: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Space.s1) {
                HStack(spacing: Space.s1) {
                    Text("Premium'a geç")
                    Image(systemName: "arrow.right")
                        .imageScale(.small)
                        .accessibilityHidden(true)
                }
                Text(isComingSoon ? "Çok yakında · ayrıntılara göz at" : "AI Şef, tarama, haftalık menü ve dahası")
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, Space.s1)
        }
        .buttonStyle(TextButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
