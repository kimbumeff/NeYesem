import NeYesemCore
import StoreKit
import SwiftUI

/// Profile section: current plan, this month's remaining free AI uses (with small meters), and
/// the next step ("Premium'a geç" card opens the paywall, "Aboneliği yönet" opens Apple's sheet).
/// Use inside a `Form`/`List`: `PremiumStatusView()`.
struct PremiumStatusView: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(AIClient.self) private var ai
    @State private var isPaywallPresented = false
    @State private var isManagingSubscription = false

    var body: some View {
        Section {
            LabeledContent("Plan") {
                Label(planName, systemImage: subscriptions.isPremium ? "checkmark.seal.fill" : "leaf")
                    .labelStyle(.titleAndIcon)
                    .fontWeight(subscriptions.isPremium ? .semibold : .regular)
                    .foregroundStyle(subscriptions.isPremium ? Color.olive : Color.inkSoft)
            }
            .accessibilityIdentifier("premium_plan")

            ForEach(AIFeature.allCases, id: \.self) { feature in
                UsageMeterRow(
                    feature: feature,
                    remaining: ai.remainingUses(feature),
                    freeLimit: UsageLimits.standard.limit(for: feature, tier: .free)
                )
            }

            if subscriptions.isPremium {
                Button("Aboneliği yönet") { isManagingSubscription = true }
                    .accessibilityIdentifier("premium_manage")
            } else {
                PremiumUpgradeCard(isComingSoon: isComingSoon) { isPaywallPresented = true }
                    .listRowInsets(EdgeInsets(top: 10, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("premium_upgrade")
            }
        } header: {
            // Presentations hang off the header: modifiers on a Section would be copied to every row.
            Text("Premium")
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
        } footer: {
            Text(footerText)
        }
    }

    /// Products did not load: the paywall will say "çok yakında", so the card does too.
    private var isComingSoon: Bool {
        subscriptions.isEnabled && subscriptions.productsState == .failed
    }

    private var planName: String {
        guard subscriptions.isPremium else { return String(localized: "Ücretsiz") }
        guard let product = subscriptions.activeProduct else { return String(localized: "Premium") }
        return String(localized: "Premium · \(product.planTitle)")
    }

    private var footerText: String {
        if subscriptions.isPremium {
            let fairUse: String = String(localized: "Adil kullanım: her biri için ayda \(UsageLimits.standard.limit(for: .chef, tier: .premium)).")
            guard let end = subscriptions.currentPeriodEnd else { return fairUse }
            let date: String = end.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "tr_TR")))
            return String(localized: "Mevcut dönem \(date) tarihinde biter; iptal etmediysen otomatik yenilenir. \(fairUse)")
        }
        return String(localized: "Ücretsiz AI hakların her ayın başında yenilenir. Premium'da sınır yok.")
    }
}

/// "AI Şef — 2/3 kaldı" with a thin meter; "Sınırsız" for premium (`remaining == nil`).
private struct UsageMeterRow: View {
    let feature: AIFeature
    let remaining: Int?
    let freeLimit: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(feature.premiumTitle, systemImage: feature.premiumSymbol)
                    .foregroundStyle(Color.ink)
                Spacer()
                Text(valueText)
                    .monospacedDigit()
                    .foregroundStyle(valueColor)
            }
            if let remaining, freeLimit > 0 {
                ProgressView(value: Double(min(max(remaining, 0), freeLimit)), total: Double(freeLimit))
                    .tint(remaining == 0 ? Color.tomato : Color.olive)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private var valueText: String {
        guard let remaining else { return String(localized: "Sınırsız") }
        return String(localized: "\(remaining)/\(freeLimit) kaldı")
    }

    private var valueColor: Color {
        guard let remaining else { return .olive }
        return remaining == 0 ? .tomato : .inkSoft
    }
}

/// The prominent "Premium'a geç" call to action in the profile.
private struct PremiumUpgradeCard: View {
    let isComingSoon: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: "sparkles")
                    .font(.system(size: 20, weight: .semibold))
                    .frame(width: 42, height: 42)
                    .background(Color.onTomato.opacity(0.18), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Premium'a geç")
                        .font(.headline)
                    Text(isComingSoon ? "Çok yakında · ayrıntılara göz at" : "AI Şef, tarama, haftalık menü ve dahası")
                        .font(.subheadline)
                        .opacity(0.9)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.onTomato)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    colors: [Color.tomato, Color.tomato.opacity(0.82)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
