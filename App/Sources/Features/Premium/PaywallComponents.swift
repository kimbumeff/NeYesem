import NeYesemCore
import StoreKit
import SwiftUI

// Building blocks of `PaywallView` (docs/design/screens/paywall.md, SYSTEM.md §v3). Both layouts
// use the same pieces; only order and headline differ. v3: a plate scene, serif headline, feature
// cards with tomato icon discs, plan options, one tomato primary in the bottom bar. No gradients.
// Prices only ever come from StoreKit.

/// "NE YESEM? PREMIUM" kicker, Archivo headline and the honest one-line promise.
struct PaywallHeadline: View {
    let title: String
    let message: String
    /// `paywall_variant_a` / `paywall_variant_b` on the headline.
    let identifier: String

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text("NE YESEM? PREMIUM")
                .typeStyle(.kicker)
                .foregroundStyle(Color.inkSoft)
            Text(verbatim: title)
                .typeStyle(.display)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(identifier)
            Text(verbatim: message)
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Variant A's highlights in one card, each with a tomato icon disc.
struct PaywallFeatureList: View {
    let limits: UsageLimits
    /// "Fiş okuma, Tarif içe aktarma, …" — every gated feature besides Şef and photo scan.
    private static var moreFeatures: String {
        AIFeature.allCases
            .filter { $0 != .chef && $0 != .photoScan }
            .map(\.premiumTitle)
            .joined(separator: ", ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(appLocalized: "Premium ile"))
            PaywallCard {
                PaywallRuledRow(
                    symbol: AIFeature.chef.premiumSymbol,
                    title: AIFeature.chef.premiumTitle,
                    text: String(appLocalized: "Elindeki malzemelere, alerjilerine ve vaktine göre sana özel tarif."),
                    quota: PaywallBenefitText.comparison(for: .chef, limits: limits)
                )
                PaywallRuledRow(
                    symbol: AIFeature.photoScan.premiumSymbol,
                    title: AIFeature.photoScan.premiumTitle,
                    text: String(appLocalized: "Buzdolabının ya da market poşetinin fotoğrafını çek, ürünler listeye gelsin. Sen onaylamadan hiçbir şey eklenmez."),
                    quota: PaywallBenefitText.comparison(for: .photoScan, limits: limits)
                )
                PaywallRuledRow(
                    symbol: "sparkles",
                    title: String(appLocalized: "Ve dahası"),
                    text: String(appLocalized: "\(Self.moreFeatures) de Premium'da rahatça kullanılır.")
                )
                PaywallRuledRow(
                    symbol: "calendar",
                    title: String(appLocalized: "Ay sonunu bekleme"),
                    text: PremiumFairUse(limits: limits).paywallText,
                    showsRule: false
                )
            }
        }
    }
}

/// What stays free, as one plain comma-separated paragraph.
struct PaywallFreeList: View {
    /// Free quotas to quote (pass `flags.usageLimits` so remote overrides show correctly).
    let limits: UsageLimits

    init(limits: UsageLimits = .funded) {
        self.limits = limits
    }

    private let freeFeatures = [String(appLocalized: "Dolabım ve manuel ekleme"), String(appLocalized: "Tarif keşfi ve favoriler"), String(appLocalized: "Alışveriş listesi"), String(appLocalized: "Ev grubu"), String(appLocalized: "Alerji filtresi")]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            SectionHeader(String(appLocalized: "Ücretsiz kalanlar"), variant: .inline)
            Text(verbatim: freeFeatures.joined(separator: ", "))
                .typeStyle(.reading)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Group {
                if AIFeature.allCases.allSatisfy({ limits.limit(for: $0, tier: .free) == 1 }) {
                    Text("Her AI özelliğini ayda bir kez ücretsiz kullanabilirsin. Fotoğraf, fiş ve tabak analizi ayrı sayılır.")
                } else {
                    Text("Ücretsiz planda her AI özelliğinin aylık hakkı ayrıdır. Kalan haklarını Profil’de görebilirsin.")
                }
            }
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Rows of a paywall list on one `raised` card.
struct PaywallCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .padding(.horizontal, Space.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

/// Icon disc, title + one sentence, hairline under (except the card's last row). Optional quota.
struct PaywallRuledRow: View {
    var symbol: String? = nil
    let title: String
    let text: String
    var quota: String? = nil
    var showsRule: Bool = true

    private static let iconDisc: CGFloat = 36

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: Space.s3) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.accent)
                        .frame(width: Self.iconDisc, height: Self.iconDisc)
                        .background(Circle().fill(Color.accent.opacity(0.12)))
                        .accessibilityHidden(true)
                }
                rowText
            }
            .padding(.vertical, Theme.rowPadding)
            if showsRule {
                Rule(.hair)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var rowText: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Text(verbatim: title)
                .typeStyle(.rowTitle)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: text)
                .typeStyle(.meta)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            if let quota {
                Text(verbatim: quota)
                    .typeStyle(.meta)
                    .monospacedDigit()
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Plans

/// Plan option (SYSTEM.md §5.18): radio, plan name, accent kicker badge, price in Archivo,
/// per-month figure and trial. Selected = 2pt `ink` border on `raised`; unselected = 1pt
/// `ruleStrong` on `paper`. The whole option is the hit area.
struct PlanOption: View {
    let product: Product
    let isSelected: Bool
    /// "En avantajlı · %25 tasarruf"; `nil` for none.
    let badge: String?
    /// "7 gün ücretsiz deneme" when this Apple ID can redeem the product's trial.
    var trialText: String? = nil

    static let minHeight: CGFloat = 72
    static let radioDiameter: CGFloat = 22
    static let radioDot: CGFloat = 10
    static let selectedBorder: CGFloat = 2
    static let border: CGFloat = 1

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        HStack(alignment: .top, spacing: Space.s3) {
            radio
            VStack(alignment: .leading, spacing: Space.s1) {
                AdaptiveStack(verticalAlignment: .firstTextBaseline, spacing: Space.s2) {
                    Text(verbatim: product.planTitle)
                        .typeStyle(.rowTitle)
                        .foregroundStyle(Color.ink)
                    if let badge {
                        Text(verbatim: AppLocale.uppercased(badge))
                            .typeStyle(.kicker)
                            .foregroundStyle(Color.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, Space.s2)
                            .padding(.vertical, Space.s1)
                            .background(Color.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
                Text(verbatim: "\(product.displayPrice)\(product.periodSuffix)")
                    .typeStyle(.numeralM)
                    .foregroundStyle(Color.ink)
                if let detail = product.monthlyEquivalentText {
                    Text(verbatim: detail)
                        .typeStyle(.meta)
                        .foregroundStyle(Color.inkSoft)
                }
                if let trialText {
                    Text(verbatim: trialText)
                        .typeStyle(.meta)
                        .foregroundStyle(Color.olive)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(Space.s4)
        .frame(maxWidth: .infinity, minHeight: Self.minHeight, alignment: .leading)
        .background(isSelected ? Color.raised : Color.paper, in: shape)
        .overlay(
            shape.strokeBorder(
                isSelected ? Color.accent : Color.ruleStrong,
                lineWidth: isSelected ? Self.selectedBorder : Self.border
            )
        )
        .contentShape(shape)
        .accessibilityElement(children: .combine)
    }

    private var radio: some View {
        ZStack {
            Circle()
                .strokeBorder(isSelected ? Color.accent : Color.ruleStrong, lineWidth: 1.5)
            if isSelected {
                Circle()
                    .fill(Color.accent)
                    .frame(width: Self.radioDot, height: Self.radioDot)
            }
        }
        .frame(width: Self.radioDiameter, height: Self.radioDiameter)
        .padding(.top, Space.s1)
        .accessibilityHidden(true)
    }
}

/// The selectable plan list shared by both layouts.
struct PaywallPlanList: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @Binding var selectedProductID: String?

    var body: some View {
        VStack(spacing: Space.s3) {
            ForEach(subscriptions.products, id: \.id) { product in
                Button {
                    selectedProductID = product.id
                } label: {
                    PlanOption(
                        product: product,
                        isSelected: product.id == selectedProductID,
                        badge: PaywallCopy.badge(for: product, among: subscriptions.products),
                        trialText: PaywallCopy.trialTag(subscriptions.freeTrial(for: product))
                    )
                }
                .buttonStyle(PressableRowStyle())
                .disabled(subscriptions.isPurchasing || subscriptions.isRestoring)
                .accessibilityAddTraits(product.id == selectedProductID ? .isSelected : [])
                .accessibilityIdentifier("paywall_plan_\(product.id)")
                #if DEBUG && targetEnvironment(simulator) && NY_CATALOG_QA
                .accessibilityValue(Text(verbatim: product.displayName.hasPrefix("NYQA-") ? "NYQA-local" : ""))
                #endif
            }
        }
        .sensoryFeedback(.selection, trigger: selectedProductID)
    }
}

/// Static stand-ins while StoreKit loads: plan-shaped outlines with a rule where the price goes.
struct PlanPlaceholderList: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: Space.s2) {
                    SkeletonBlock(width: 96)
                    SkeletonBlock(width: 140, height: Space.s5)
                }
                .padding(Space.s4)
                .frame(maxWidth: .infinity, minHeight: PlanOption.minHeight, alignment: .leading)
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                        .strokeBorder(Color.ruleStrong, lineWidth: PlanOption.border)
                )
            }
            LoadingLine(text: String(appLocalized: "Fiyatlar yükleniyor"))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Fiyatlar yükleniyor")
        .accessibilityIdentifier("paywall_loading")
    }
}

/// Shown when StoreKit returns no products: honest, retryable, no container.
struct PremiumComingSoonCard: View {
    let retry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            Text("Planlar yüklenemedi")
                .typeStyle(.title2)
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            Text("App Store’dan güncel fiyatları alamadık. Ücretsiz özellikleri kullanmaya devam edebilirsin.")
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Text("İnternet bağlantın yoksa bağlanıp tekrar deneyebilirsin.")
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Button("Tekrar dene", action: retry)
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("paywall_retry")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("paywall_coming_soon")
    }
}

/// One quiet line in place of the plans ("Satın alma bu sürümde kapalı.").
struct PaywallNotice: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .typeStyle(.meta)
            .foregroundStyle(Color.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, Space.s2)
    }
}

/// "Premium açık" statement (already premium, or right after a purchase).
struct PremiumActiveCard: View {
    let limits: UsageLimits
    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Rule(.section)
            Text("Premium açık")
                .accessibilityIdentifier("paywall_active")
                #if targetEnvironment(simulator)
                .onAppear {
                    guard ProcessInfo.processInfo.arguments.contains("-localStoreKitTest") else { return }
                    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                        CFNotificationName(rawValue: "com.neyesem.uitest.checkout.card" as CFString), nil, nil, true)
                }
                #endif
                .typeStyle(.title2)
                .foregroundStyle(Color.olive)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: PremiumFairUse(limits: limits).activeText)
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Restore, the auto-renewal disclosure App Review requires, and the legal links.
struct PaywallLegalFooter: View {
    @Environment(SubscriptionStore.self) private var subscriptions

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            Rule(.hair)
            if subscriptions.isEnabled && !subscriptions.isPremium {
                Button {
                    Task { subscriptions.message = await subscriptions.restorePurchases() }
                } label: {
                    if subscriptions.isRestoring {
                        ProgressView().tint(Color.ink)
                    } else {
                        Text("Satın alımları geri yükle")
                    }
                }
                .buttonStyle(TextButtonStyle())
                .disabled(subscriptions.isRestoring || subscriptions.isPurchasing)
                .accessibilityIdentifier("paywall_restore")
            }
            if !subscriptions.isPremium {
                RedeemCodeButton()
                    .disabled(subscriptions.isPurchasing || subscriptions.isRestoring)
            }

            Text("Premium, otomatik yenilenen bir aboneliktir. Ödeme, satın almayı onayladığında Apple hesabından alınır. Abonelik, dönem bitiminden en az 24 saat önce iptal edilmezse aynı süre ve fiyatla otomatik olarak yenilenir; yenileme ücreti dönem bitmeden önceki 24 saat içinde tahsil edilir. Aboneliğini App Store'daki hesap ayarlarından yönetebilir veya iptal edebilirsin.")
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            // Side by side, stacked at accessibility text sizes; each link is a 44pt text button.
            AdaptiveStack(spacing: Space.s5) {
                Link("Kullanım Koşulları", destination: PremiumConfig.termsURL)
                    .frame(minHeight: Theme.minHit)
                Link("Gizlilik Politikası", destination: PremiumConfig.privacyURL)
                    .frame(minHeight: Theme.minHit)
            }
            .typeStyle(.button)
            .foregroundStyle(Color.cobalt)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
            PaywallNotice(text: String(appLocalized: "Satın alma bu sürümde kapalı."))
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

/// Bottom action bar (paywall ⑨): price / trial / auto-renewal line first, then the screen's one
/// coral primary. Shown only when products loaded and the user is not premium yet.
struct PaywallCTA: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    private let product: Product?
    private let purchase: (Product) -> Void

    init(product: Product?, purchase: @escaping (Product) -> Void) {
        self.product = product
        self.purchase = purchase
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            if let product {
                Text(PaywallCopy.priceDisclosure(for: product, trial: trial))
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("paywall_price_disclosure")
            }
            Button {
                if let product {
                    purchase(product)
                }
            } label: {
                if subscriptions.isPurchasing {
                    Text("Apple’dan yanıt bekleniyor")
                } else {
                    Text(PaywallCopy.purchaseTitle(for: product, trial: trial))
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(product == nil || subscriptions.isPurchasing || subscriptions.isRestoring)
            .accessibilityIdentifier("paywall_purchase")
        }
        .motion(.appear, value: product?.id)
    }

    private var trial: Product.SubscriptionOffer? {
        product.flatMap { subscriptions.freeTrial(for: $0) }
    }
}

/// Pins `PaywallCTA` under the scroll view with a hairline, when purchasing is possible.
struct PaywallBottomBar: ViewModifier {
    @Environment(SubscriptionStore.self) private var subscriptions
    let product: Product?
    let purchase: (Product) -> Void

    private var showsBar: Bool {
        subscriptions.isEnabled && !subscriptions.isPremium
            && subscriptions.productsState == .loaded && !subscriptions.products.isEmpty
    }

    func body(content: Content) -> some View {
        // Keep the scroll viewport and the purchase button in disjoint hit-test regions.
        // A plan scrolling behind a safeAreaInset can otherwise appear tappable under the CTA.
        VStack(spacing: 0) {
            content
                .frame(maxHeight: .infinity)
                .clipped()
                .contentShape(Rectangle())
            if showsBar {
                VStack(spacing: 0) {
                    Rule(.hair)
                    PaywallCTA(product: product, purchase: purchase)
                        .screenMargin()
                        .padding(.vertical, Space.s4)
                }
                .background(Color.paper)
                .readableContentWidth()
                .layoutPriority(1)
            }
        }
        .background(Color.paper.ignoresSafeArea())
    }
}

/// Plates cut by the screen edges: the paywall's picture (no photo set yet). Decorative.
struct PaywallTableScene: View {
    let assets: [String]
    let titles: [String]
    var plateFraction: CGFloat = 0.5
    var maxPlate: CGFloat = 300

    private func plateSize(_ width: CGFloat) -> CGFloat { min(width * plateFraction, maxPlate) }

    /// The row is wider than the screen on purpose (plates cut by the edges). It sits in an
    /// overlay over a one-plate-tall box, so it never widens the scroll content: a too-wide row
    /// pushes the whole paywall, legal links included, partly off-screen.
    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .containerRelativeFrame(.horizontal) { width, _ in plateSize(width) }
            .frame(maxWidth: .infinity)
            .overlay {
                HStack(spacing: Space.s3) {
                    ForEach(Array(assets.enumerated()), id: \.offset) { index, asset in
                        PlateImage(assetName: asset, title: titles.indices.contains(index) ? titles[index] : "", size: .hero)
                            .containerRelativeFrame(.horizontal) { width, _ in plateSize(width) }
                    }
                }
                .fixedSize()
            }
            .accessibilityHidden(true)
    }
}
