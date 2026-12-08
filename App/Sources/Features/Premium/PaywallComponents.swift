import NeYesemCore
import StoreKit
import SwiftUI

// Building blocks of `PaywallView`. Prices only ever come from StoreKit.

/// Top of the paywall: badge icon, title and a one-line promise.
struct PaywallHero: View {
    let isPremium: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.tomato.opacity(0.12))
                    .frame(width: 64, height: 64)
                Image(systemName: isPremium ? "checkmark.seal.fill" : "sparkles")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(isPremium ? Color.olive : Color.tomato)
            }
            .accessibilityHidden(true)

            Text("NE YESEM? PREMIUM")
                .font(.eyebrow)
                .tracking(0.6)
                .foregroundStyle(Color.tomato)
            Text(isPremium ? "Premium seninle" : "Dolabını fotoğrafla doldur, tarifini Şef'e yazdır")
                .font(.display(30))
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("paywall_variant_a")
            Text("Ne Yesem? ücretsiz kalıyor. Premium, AI özelliklerini ay boyunca dert etmeden kullanmak isteyenler için.")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// What Premium adds. Only features the code actually gates (`AIFeature`) are listed.
struct PaywallFeatureList: View {
    /// "Fiş okuma, Tarif içe aktarma, …" — every gated feature besides Şef and photo scan.
    private static var moreFeatures: String {
        AIFeature.allCases
            .filter { $0 != .chef && $0 != .photoScan }
            .map(\.premiumTitle)
            .joined(separator: ", ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeading(title: String(localized: "Premium ile"))
            PaywallBullet(
                symbol: AIFeature.chef.premiumSymbol,
                title: String(localized: "Sınırsız \(AIFeature.chef.premiumTitle)"),
                text: String(localized: "Elindeki malzemelere, alerjilerine ve vaktine göre sana özel tarif.")
            )
            PaywallBullet(
                symbol: AIFeature.photoScan.premiumSymbol,
                title: String(localized: "Sınırsız \(AIFeature.photoScan.premiumTitle)"),
                text: String(localized: "Buzdolabının ya da market poşetinin fotoğrafını çek, ürünler listeye gelsin. Sen onaylamadan hiçbir şey eklenmez.")
            )
            PaywallBullet(
                symbol: "plus.circle",
                title: String(localized: "Ve dahası"),
                text: String(localized: "\(Self.moreFeatures) de Premium'da rahatça kullanılır.")
            )
            PaywallBullet(
                symbol: "calendar.badge.clock",
                title: String(localized: "Ay sonunu bekleme"),
                text: String(localized: "Aylık ücretsiz hak sayısı yerine dilediğin kadar kullan (adil kullanım: her biri için ayda \(UsageLimits.standard.limit(for: .photoScan, tier: .premium))).")
            )
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

/// What stays free, so the paywall never implies the app is unusable without paying.
struct PaywallFreeList: View {
    /// Free quotas to quote (pass `flags.usageLimits` so remote overrides show correctly).
    let limits: UsageLimits

    init(limits: UsageLimits = .standard) {
        self.limits = limits
    }

    private let freeFeatures = [String(localized: "Dolabım ve manuel ekleme"), String(localized: "Tarif keşfi ve favoriler"), String(localized: "Alışveriş listesi"), String(localized: "Ev grubu"), String(localized: "Alerji filtresi")]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: String(localized: "Ücretsiz kalanlar"))
            ForEach(freeFeatures, id: \.self) { feature in
                Label(feature, systemImage: "checkmark")
                    .font(.subheadline)
                    .foregroundStyle(Color.ink)
                    .labelStyle(OliveCheckLabelStyle())
            }
            Text("Ücretsiz planda her ay \(limits.limit(for: .photoScan, tier: .free)) fotoğraf tarama ve \(limits.limit(for: .chef, tier: .free)) AI Şef tarifi de var.")
                .font(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
    }
}

/// One selectable subscription option.
struct PlanOptionRow: View {
    let product: Product
    let isSelected: Bool
    /// "En avantajlı" ribbon text; `nil` for no ribbon.
    let badge: String?
    /// "7 gün ücretsiz deneme" when this Apple ID can redeem the product's trial.
    var trialText: String? = nil
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(isSelected ? Color.tomato : Color.inkSoft)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                if let badge {
                    Text(badge)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.onTomato)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.tomato, in: Capsule())
                }
                Text(product.planTitle)
                    .font(.display(19))
                    .foregroundStyle(Color.ink)
                if let detail = product.monthlyEquivalentText {
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(Color.inkSoft)
                }
                if let trialText {
                    Label(trialText, systemImage: "gift")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.olive)
                }
                // Accessibility text sizes: the price goes under the plan name instead of squeezing it.
                if dynamicTypeSize.isAccessibilitySize {
                    price
                }
            }
            Spacer(minLength: 8)
            if !dynamicTypeSize.isAccessibilitySize {
                price
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .fill(isSelected ? Color.tomato.opacity(0.06) : Color.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .strokeBorder(isSelected ? Color.tomato : Color.rule, lineWidth: isSelected ? 2 : 1)
        )
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var price: some View {
        Text("\(product.displayPrice)\(product.periodSuffix)")
            .font(.headline)
            .monospacedDigit()
            .foregroundStyle(Color.ink)
    }
}

/// Redacted stand-ins while StoreKit loads, so the layout does not jump.
struct PlanPlaceholderList: View {
    var body: some View {
        VStack(spacing: 10) {
            ForEach(0..<2, id: \.self) { _ in
                HStack(spacing: 14) {
                    Image(systemName: "circle")
                        .font(.title2)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Yıllık plan")
                            .font(.display(19))
                        Text("Aylık yaklaşık 00,00 ₺")
                            .font(.footnote)
                    }
                    Spacer(minLength: 8)
                    Text("000,00 ₺ / yıl")
                        .font(.headline)
                }
                .foregroundStyle(Color.inkSoft)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardSurface()
            }
            Text("Premium'a geç")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(Color.well, in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
                .padding(.top, 6)
        }
        .redacted(reason: .placeholder)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Fiyatlar yükleniyor")
        .accessibilityIdentifier("paywall_loading")
    }
}

/// Shown when StoreKit returns no products: the subscriptions are not live yet (or the
/// device is offline). Friendly, honest, and retryable instead of a broken screen.
struct PremiumComingSoonCard: View {
    let retry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Premium çok yakında", systemImage: "hourglass")
                .font(.headline)
                .foregroundStyle(Color.ink)
            Text("Abonelik seçeneklerini şu anda gösteremiyoruz. Premium planlar hazırlanıyor; bu sırada ücretsiz hakların her ay yenilenmeye devam ediyor.")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Text("İnternet bağlantın yoksa bağlanıp tekrar deneyebilirsin.")
                .font(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Button("Tekrar dene", action: retry)
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("paywall_retry")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .accessibilityIdentifier("paywall_coming_soon")
    }
}

struct PaywallNotice: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(Color.inkSoft)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
    }
}

struct PremiumActiveCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Premium açık", systemImage: "checkmark.seal.fill")
                .font(.headline)
                .foregroundStyle(Color.olive)
            Text("Tarama, AI Şef, fiş okuma, haftalık menü ve diğer AI özelliklerini rahatça kullanabilirsin. Adil kullanım için her biri ayda \(UsageLimits.standard.limit(for: .chef, tier: .premium)) kullanımla sınırlı; bu sınıra ulaştıysan ay başında yenilenir.")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

/// Restore, the auto-renewal disclosure App Review requires, and the legal links.
struct PaywallLegalFooter: View {
    @Environment(SubscriptionStore.self) private var subscriptions

    var body: some View {
        VStack(spacing: 14) {
            if subscriptions.isEnabled && !subscriptions.isPremium {
                Button {
                    Task { await subscriptions.restorePurchases() }
                } label: {
                    if subscriptions.isRestoring {
                        ProgressView()
                    } else {
                        Label("Satın alımları geri yükle", systemImage: "arrow.clockwise")
                    }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.ink)
                .disabled(subscriptions.isRestoring || subscriptions.isPurchasing)
                .accessibilityIdentifier("paywall_restore")
            }

            Text("Premium, otomatik yenilenen bir aboneliktir. Ödeme, satın almayı onayladığında Apple hesabından alınır. Abonelik, dönem bitiminden en az 24 saat önce iptal edilmezse aynı süre ve fiyatla otomatik olarak yenilenir; yenileme ücreti dönem bitmeden önceki 24 saat içinde tahsil edilir. Aboneliğini App Store'daki hesap ayarlarından yönetebilir veya iptal edebilirsin.")
                .font(.caption)
                .foregroundStyle(Color.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            // Side by side, stacked at accessibility text sizes; each link gets a 44pt touch area.
            AdaptiveStack(horizontalAlignment: .center, spacing: 18) {
                Link(destination: PremiumConfig.termsURL) {
                    Text("Kullanım Koşulları").expandedHitArea(14, edges: .vertical)
                }
                Link(destination: PremiumConfig.privacyURL) {
                    Text("Gizlilik Politikası").expandedHitArea(14, edges: .vertical)
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color.ink)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
}

/// The plan area's non-happy states (purchases off, loading, not live yet) shared by both
/// layouts; `loaded` is only built when StoreKit returned products.
struct PaywallPlanStates<Loaded: View>: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    private let loaded: () -> Loaded

    init(@ViewBuilder loaded: @escaping () -> Loaded) {
        self.loaded = loaded
    }

    var body: some View {
        if !subscriptions.isEnabled {
            PaywallNotice(text: String(localized: "Satın alma bu sürümde kapalı."))
        } else {
            switch subscriptions.productsState {
            case .idle, .loading:
                PlanPlaceholderList()
            case .failed:
                comingSoon
            case .loaded:
                if subscriptions.products.isEmpty {
                    comingSoon
                } else {
                    loaded()
                }
            }
        }
    }

    private var comingSoon: some View {
        PremiumComingSoonCard {
            Task { await subscriptions.loadProducts() }
        }
    }
}

/// Purchase button plus the price / trial / auto-renewal line right under it.
struct PaywallCTA: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    private let product: Product?
    private let purchase: (Product) -> Void

    init(product: Product?, purchase: @escaping (Product) -> Void) {
        self.product = product
        self.purchase = purchase
    }

    var body: some View {
        VStack(spacing: 10) {
            Button {
                if let product {
                    purchase(product)
                }
            } label: {
                if subscriptions.isPurchasing {
                    ProgressView().tint(Color.onTomato)
                } else {
                    Text(PaywallCopy.purchaseTitle(for: product, trial: trial))
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(product == nil || subscriptions.isPurchasing || subscriptions.isRestoring)
            .accessibilityIdentifier("paywall_purchase")

            if let product {
                Text(PaywallCopy.priceDisclosure(for: product, trial: trial))
                    .font(.footnote)
                    .foregroundStyle(Color.inkSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("paywall_price_disclosure")
            }
        }
        .padding(.top, 6)
    }

    private var trial: Product.SubscriptionOffer? {
        product.flatMap { subscriptions.freeTrial(for: $0) }
    }
}

// MARK: - Small pieces

struct PaywallBullet: View {
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.tomato)
                .frame(width: 38, height: 38)
                .background(Color.tomato.opacity(0.12), in: RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct OliveCheckLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.icon
                .font(.footnote.weight(.bold))
                .foregroundStyle(Color.olive)
            configuration.title
        }
    }
}
