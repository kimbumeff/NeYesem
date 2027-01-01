import NeYesemCore
import StoreKit
import SwiftUI

/// The account plan, its actions and one row per monthly allowance.
/// The surrounding profile presents both sheets even when this section scrolls offscreen.
struct PremiumStatusView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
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
            VStack(alignment: .leading, spacing: Space.s2) {
                planSummary
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Plan"))
                    .accessibilityValue(Text(verbatim: planName))
                    .accessibilityIdentifier("premium_plan")

                if subscriptions.isPremium {
                    Text(verbatim: renewalText)
                        .typeStyle(.callout)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("premium_renewal_status")
                }
            }
            .padding(.vertical, Space.s3)

            if subscriptions.isEnabled {
                Button {
                    Task { restoreResult = await subscriptions.restorePurchases() }
                } label: {
                    HStack(spacing: Space.s2) {
                        if subscriptions.isRestoring {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .accessibilityHidden(true)
                        }
                        Text("Satın alımları geri yükle")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, minHeight: Theme.minHit, alignment: .leading)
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

            ForEach(allowances, id: \.self) { feature in
                UsageMeterRow(
                    feature: feature,
                    remaining: ai.remainingUses(feature),
                    limits: flags.usageLimits
                )
            }

            if subscriptions.isPremium {
                Button {
                    isManagingSubscription = true
                } label: {
                    HStack(spacing: Space.s2) {
                        Text("Aboneliği yönet")
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .imageScale(.small)
                            .accessibilityHidden(true)
                    }
                }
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

    private var planSummary: some View {
        HStack(spacing: Space.s3) {
            if !typeSize.isAccessibilitySize {
                Image(systemName: subscriptions.isPremium ? "checkmark.seal.fill" : "person.crop.circle")
                    .font(.title2)
                    .foregroundStyle(subscriptions.isPremium ? Color.olive : Color.inkSoft)
                    .frame(minWidth: Theme.minHit, minHeight: Theme.minHit)
                    .background(Color.paper, in: Circle())
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Space.s1) {
                Text("Plan")
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
                Text(verbatim: planName)
                    .typeStyle(.title2)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Photo, receipt and dish recognition all spend from the same balance.
    /// Keep the order of the first appearance of each feature pool.
    private var allowances: [AIFeature] {
        var seen = Set<AIFeature>()
        return AIFeature.allCases.filter { feature in
            guard !seen.contains(feature) else { return false }
            seen.formUnion(flags.usageLimits.pool(of: feature, tier: subscriptions.isPremium ? .premium : .free))
            return true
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
        return String(appLocalized: "Ücretsiz AI hakları ay başında yenilenir.")
    }
}

/// Free accounts show remaining uses. Subscribers see monthly caps, never a balance.
private struct UsageMeterRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let feature: AIFeature
    let remaining: Int?
    let limits: UsageLimits

    private var otherTitles: String {
        let pool = limits.pool(of: feature, tier: remaining == nil ? .premium : .free)
        return AIFeature.allCases.filter { $0 != feature && pool.contains($0) }
            .map(\.premiumTitle).joined(separator: " · ")
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
            if !typeSize.isAccessibilitySize {
                Image(systemName: feature.premiumSymbol)
                    .font(.body)
                    .foregroundStyle(Color.inkSoft)
                    .frame(minWidth: Space.s6)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Space.s1) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                        title.fixedSize(horizontal: true, vertical: true)
                        Spacer(minLength: 0)
                        quantity.fixedSize(horizontal: true, vertical: true)
                    }
                    VStack(alignment: .leading, spacing: Space.s1) {
                        title
                        quantity
                    }
                }
                let limit = limits.limit(for: feature, tier: .free)
                if let remaining, limit > 0 {
                    ProgressView(value: Double(min(max(remaining, 0), limit)), total: Double(limit))
                        .progressViewStyle(.linear)
                        .tint(remaining > 0 ? Color.olive : Color.cobalt)
                        .accessibilityHidden(true)
                }
                if !otherTitles.isEmpty {
                    Text(verbatim: otherTitles)
                        .typeStyle(.footnote)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, Space.s2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [feature.premiumTitle, otherTitles]
            .filter { !$0.isEmpty }.joined(separator: ", ")))
        .accessibilityValue(Text(verbatim: valueText))
    }

    private var title: some View {
        Text(verbatim: feature.premiumTitle)
            .typeStyle(.body)
            .foregroundStyle(Color.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var quantity: some View {
        Text(verbatim: valueText)
            .typeStyle(.numeralS)
            .foregroundStyle(valueColor)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var valueText: String {
        guard let remaining else {
            let premiumLimit: Int = limits.limit(for: feature, tier: .premium)
            return String(appLocalized: "ayda \(premiumLimit)")
        }
        let freeLimit = limits.limit(for: feature, tier: .free)
        if freeLimit == 0 { return String(appLocalized: "Yalnızca Premium") }
        return String(appLocalized: "\(remaining)/\(freeLimit) kaldı")
    }

    private var valueColor: Color {
        guard let remaining else { return .olive }
        return remaining == 0 ? .cobalt : .ink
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
