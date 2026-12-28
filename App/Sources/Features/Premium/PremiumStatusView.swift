import NeYesemCore
import StoreKit
import SwiftUI

/// Profile section (profile.md ②): current plan, this month's remaining free AI uses as a
/// typographic table (Archivo numerals, no icons or meters), and the next step ("Premium'a geç"
/// text action opens the paywall, "Aboneliği yönet" opens Apple's sheet).
/// The surrounding profile presents both sheets even when this section scrolls offscreen.
struct PremiumStatusView: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(RemoteFlags.self) private var flags
    @Environment(AIClient.self) private var ai
    @Binding var isPaywallPresented: Bool
    @Binding var isManagingSubscription: Bool
    @State private var restoreResult: String?
    @Environment(AccountService.self) private var account
    @State private var checkingLink = false

    var body: some View {
        Section {
            LabeledContent("Plan") {
                Text(verbatim: planName)
                    .typeStyle(subscriptions.isPremium ? .rowTitle : .body)
                    .foregroundStyle(subscriptions.isPremium ? Color.olive : Color.inkSoft)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Plan"))
            .accessibilityValue(Text(verbatim: planName))
            .accessibilityIdentifier("premium_plan")

            if subscriptions.isPremium {
                Text(verbatim: renewalText)
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("premium_renewal_status")
            }
            if subscriptions.isEnabled {
                Button {
                    Task { restoreResult = await subscriptions.restorePurchases() }
                } label: {
                    HStack {
                        Text("Satın alımları geri yükle")
                            .fixedSize(horizontal: false, vertical: true)
                        if subscriptions.isRestoring { ProgressView() }
                    }
                    .frame(minHeight: 44)
                }
                .buttonStyle(TextButtonStyle())
                .disabled(subscriptions.isRestoring || subscriptions.isPurchasing)
                .accessibilityIdentifier("premium_restore")
                .alert("Premium", isPresented: Binding(
                    get: { restoreResult != nil },
                    set: { if !$0 { restoreResult = nil } }
                )) {
                    Button("Tamam", role: .cancel) {}
                } message: {
                    Text(verbatim: restoreResult ?? "")
                }
            }

            if subscriptions.isPremium, let session = account.purchaseSession {
                Button("Mevcut bulut bağlantısını doğrula") {
                    guard !checkingLink else { return }
                    checkingLink = true
                    Task {
                        defer { checkingLink = false }
                        let confirmed = await PurchaseLink.recover(session, account: account)
                        guard session == account.purchaseSession else { return }
                        restoreResult = confirmed
                            ? String(appLocalized: "Bulut hakkın doğrulandı.")
                            : String(appLocalized: "Cihazdaki Premium hakkın korunuyor. Bulut hakkı doğrulanamadı.")
                    }
                }
                .disabled(checkingLink || subscriptions.isRestoring || subscriptions.isPurchasing)
                .accessibilityIdentifier("premium_verify_existing")
            }

            ForEach(AIFeature.allCases, id: \.self) { feature in
                UsageMeterRow(
                    feature: feature,
                    remaining: ai.remainingUses(feature),
                    limits: flags.usageLimits
                )
            }

            if subscriptions.isPremium {
                Button("Aboneliği yönet") { isManagingSubscription = true }
                    .buttonStyle(TextButtonStyle())
                    .accessibilityIdentifier("premium_manage")
            } else {
                PremiumUpgradeCard(loadFailed: loadFailed) { isPaywallPresented = true }
                    .accessibilityIdentifier("premium_upgrade")
                RedeemCodeButton()
            }
        } header: {
            ProfileSectionHead(title: String(appLocalized: "Premium"))
        } footer: {
            Text(footerText)
        }
    }

    /// Opening the paywall retries a failed catalog request.
    private var loadFailed: Bool {
        subscriptions.isEnabled && subscriptions.productsState == .failed
    }

    private var planName: String {
        guard subscriptions.isPremium else { return String(appLocalized: "Ücretsiz") }
        guard let product = subscriptions.activeProduct else { return String(appLocalized: "Premium") }
        return String(appLocalized: "Premium · \(product.planTitle)")
    }

    private var renewalText: String {
        if subscriptions.inGracePeriod {
            return String(appLocalized: "Premium erişimin sürüyor. Ödeme durumunu Apple hesabından kontrol et.")
        }
        guard let end = subscriptions.currentPeriodEnd, end > Date(),
              let renews = subscriptions.willAutoRenew else {
            return String(appLocalized: "Premium aktif. Yenileme durumunu Aboneliği yönet bölümünden kontrol edebilirsin.")
        }
        let date: String = end.formatted(.dateTime.day().month(.wide).year().hour().minute().locale(AppLocale.locale))
        if subscriptions.isFreeTrial {
            return renews
                ? String(appLocalized: "Ücretsiz denemen \(date) tarihinde sona erecek. Ardından ücretli aboneliğin başlayacak.")
                : String(appLocalized: "Yenileme kapalı. Ücretsiz denemen \(date) tarihine kadar geçerli.")
        }
        return renews
            ? String(appLocalized: "Sonraki yenileme tarihi \(date).")
            : String(appLocalized: "Yenileme kapalı. Premium erişimin \(date) tarihine kadar geçerli.")
    }

    private var footerText: String {
        if subscriptions.isPremium {
            return PremiumFairUse(limits: flags.usageLimits).footerText
        }
        return String(appLocalized: "Fotoğraf, fiş ve tabak analizi aynı hakkı paylaşır. Hakların ay başında yenilenir.")
    }
}

/// "AI Şef ········ 2/3 kaldı": name in `body`, value in Archivo numerals; the premium fair-use
/// cap ("ayda 200") for premium (`remaining == nil`). Coral only when the quota is used up.
private struct UsageMeterRow: View {
    let feature: AIFeature
    let remaining: Int?
    let limits: UsageLimits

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
            let premiumLimit: Int = limits.limit(for: feature, tier: .premium)
            return String(appLocalized: "ayda \(premiumLimit)")
        }
        let freeLimit = limits.limit(for: feature, tier: .free)
        return String(appLocalized: "\(remaining)/\(freeLimit) kaldı")
    }

    private var valueColor: Color {
        guard let remaining else { return .olive }
        return remaining == 0 ? .accent : .inkSoft
    }
}

/// "Premium'a geç →" text action (SecondaryAction in profile.md), with a one-line hint.
private struct PremiumUpgradeCard: View {
    let loadFailed: Bool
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
                Text(loadFailed ? "Planları yeniden yükle" : "AI Şef, tarama, haftalık menü ve dahası")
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
