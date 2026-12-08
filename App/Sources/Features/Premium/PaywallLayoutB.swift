import NeYesemCore
import StoreKit
import SwiftUI

// MARK: - Variant B

/// Illustrated paywall (A/B variant `.b`): edge-to-edge collage of bundled recipe artwork,
/// plan cards with the yearly plan highlighted, then every Premium AI feature with its honest
/// free / fair-use numbers. Same purchase, restore and legal pieces as variant A.
struct PaywallLayoutB: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @Binding private var selectedProductID: String?
    private let limits: UsageLimits
    private let purchase: (Product) -> Void

    init(selectedProductID: Binding<String?>, limits: UsageLimits, purchase: @escaping (Product) -> Void) {
        _selectedProductID = selectedProductID
        self.limits = limits
        self.purchase = purchase
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PaywallCollageHeader(isPremium: subscriptions.isPremium)
                VStack(alignment: .leading, spacing: 26) {
                    if subscriptions.isPremium {
                        PremiumActiveCard()
                    } else {
                        plans
                        PaywallBenefitList(limits: limits)
                        PaywallFreeList(limits: limits)
                    }
                    PaywallLegalFooter()
                }
                .padding(.horizontal, 20)
                .padding(.top, 22)
                .padding(.bottom, 24)
            }
        }
        .ignoresSafeArea(edges: .top)
        .readableContentWidth()
        .paperBackground()
        .toolbarBackground(.hidden, for: .navigationBar)
    }

    private var plans: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: String(localized: "Planını seç"))
            PaywallPlanStates {
                VStack(spacing: 12) {
                    ForEach(subscriptions.products, id: \.id) { product in
                        Button {
                            selectedProductID = product.id
                        } label: {
                            PaywallPlanCard(
                                product: product,
                                isSelected: product.id == selectedProductID,
                                badge: PaywallCopy.badge(for: product, among: subscriptions.products),
                                trialText: PaywallCopy.trialTag(subscriptions.freeTrial(for: product))
                            )
                        }
                        .buttonStyle(PressableCardStyle())
                        .accessibilityAddTraits(product.id == selectedProductID ? .isSelected : [])
                        .accessibilityIdentifier("paywall_plan_\(product.id)")
                    }
                    PaywallCTA(product: selectedProduct, purchase: purchase)
                }
            }
        }
    }

    private var selectedProduct: Product? {
        subscriptions.products.first { $0.id == selectedProductID }
    }
}

// MARK: - Header

/// Staggered, slightly tilted collage of bundled dish illustrations that fades into the paper,
/// with the title block overlapping its lower edge.
struct PaywallCollageHeader: View {
    let isPremium: Bool

    /// Bundled assets (Assets.xcassets/Illustrations); one inner array per column.
    private static let artwork: [[String]] = [
        ["recipe-menemen", "recipe-manti"],
        ["recipe-karniyarik", "recipe-sutlac"],
        ["recipe-mercimek-corbasi", "recipe-kisir"],
    ]
    private static let columnOffsets: [CGFloat] = [0, -48, 16]
    private static let collageHeight: CGFloat = 330
    private static let tileHeight: CGFloat = 170

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            collage
            titleBlock
                .padding(.horizontal, 20)
                .padding(.top, -64)
        }
    }

    private var collage: some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(Self.artwork.indices, id: \.self) { column in
                VStack(spacing: 10) {
                    ForEach(Self.artwork[column], id: \.self) { name in
                        IllustrationTile(name: name, cornerRadius: 22)
                            .frame(height: Self.tileHeight)
                            .softShadow(strength: 0.6)
                    }
                }
                .offset(y: Self.columnOffsets[column])
            }
        }
        .padding(.horizontal, -18)
        .rotationEffect(.degrees(-5))
        .scaleEffect(1.08)
        .frame(maxWidth: .infinity)
        .frame(height: Self.collageHeight)
        .clipped()
        .overlay(alignment: .top) {
            // Keeps the status bar and the "Kapat" button readable over the artwork.
            LinearGradient(colors: [Color.paper.opacity(0.85), Color.paper.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(height: 120)
        }
        .overlay(alignment: .bottom) {
            LinearGradient(colors: [Color.paper.opacity(0), Color.paper.opacity(0.9), Color.paper], startPoint: .top, endPoint: .bottom)
                .frame(height: 170)
        }
        .accessibilityHidden(true)
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("NE YESEM? PREMIUM")
                .font(.eyebrow)
                .tracking(0.6)
                .foregroundStyle(Color.onTomato)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Theme.tomatoGradient, in: Capsule())
            Text(isPremium ? "Premium seninle, afiyet olsun" : "Dolabındakiler, Şef'in elinde lezzete dönüşsün")
                .font(.display(32))
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("paywall_variant_b")
            Text("Ne Yesem? ücretsiz kalıyor. Premium; tarama, Şef, haftalık menü ve tabak analizini her gün rahatça kullanmak isteyenler için.")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Plans

/// Large, selectable plan card. Price, period and the monthly equivalent all come from StoreKit.
struct PaywallPlanCard: View {
    let product: Product
    let isSelected: Bool
    let badge: String?
    let trialText: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let badge {
                Text(badge)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.onTomato)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Theme.tomatoGradient, in: Capsule())
            }
            HStack(alignment: .firstTextBaseline) {
                Text(product.planTitle)
                    .font(.display(22))
                    .foregroundStyle(Color.ink)
                Spacer(minLength: 8)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isSelected ? Color.tomato : Color.inkSoft)
                    .accessibilityHidden(true)
            }
            Text("\(product.displayPrice)\(product.periodSuffix)")
                .font(.rounded(.title3, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(Color.ink)
            if let monthly = product.monthlyEquivalentText {
                Text(monthly)
                    .font(.footnote)
                    .foregroundStyle(Color.inkSoft)
            }
            if let trialText {
                Label(trialText, systemImage: "gift.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.olive)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.olive.opacity(0.12), in: Capsule())
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .fill(isSelected ? Color.tomato.opacity(0.07) : Color.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .strokeBorder(isSelected ? Color.tomato : Color.rule, lineWidth: isSelected ? 2 : 1)
        )
        .softShadow(strength: isSelected ? 0.8 : 0.3)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Benefits

/// Every gated AI feature with what it does and the honest monthly numbers per plan.
struct PaywallBenefitList: View {
    let limits: UsageLimits

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeading(title: String(localized: "Premium'da neler var?"))
            ForEach(AIFeature.allCases, id: \.self) { feature in
                PaywallBenefitRow(
                    feature: feature,
                    freeLimit: limits.limit(for: feature, tier: .free),
                    premiumLimit: limits.limit(for: feature, tier: .premium)
                )
            }
            Text("Premium'da da adil kullanım için aylık bir üst sınır var; tüm haklar her ayın başında yenilenir.")
                .font(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .accessibilityIdentifier("paywall_benefits")
    }
}

private struct PaywallBenefitRow: View {
    let feature: AIFeature
    let freeLimit: Int
    let premiumLimit: Int

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: feature.premiumSymbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 40, height: 40)
                .background(tint.opacity(0.14), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(feature.premiumTitle)
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                Text(summary)
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                Text(quotaText)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(tint)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var quotaText: String {
        let free: String = freeLimit > 0 ? String(localized: "Ücretsiz: ayda \(freeLimit)") : String(localized: "Yalnızca Premium")
        return String(localized: "\(free) · Premium: ayda \(premiumLimit)")
    }

    private var tint: Color {
        switch feature {
        case .photoScan, .recipeImport: return .tomato
        case .chef, .dishAnalysis: return .olive
        case .receiptScan, .chefChat: return .plum
        case .mealPlan: return .amber
        }
    }

    private var summary: String {
        switch feature {
        case .photoScan:
            return String(localized: "Buzdolabının ya da market poşetinin fotoğrafını çek, ürünler listeye gelsin. Sen onaylamadan hiçbir şey eklenmez.")
        case .chef:
            return String(localized: "Elindeki malzemelere, alerjilerine ve vaktine göre sana özel tarif.")
        case .receiptScan:
            return String(localized: "Market fişini okut, aldıkların dolabına eklensin.")
        case .recipeImport:
            return String(localized: "Beğendiğin tarifleri kendi tarif kitabına aktar.")
        case .mealPlan:
            return String(localized: "Dolabına ve damak tadına göre haftalık menü planla.")
        case .chefChat:
            return String(localized: "Pişirirken aklına takılanı Şef'e sor: ikame, süre, püf noktası.")
        case .dishAnalysis:
            return String(localized: "Tabağının fotoğrafını çek, besin değerlerine ve benzer tariflere göz at.")
        }
    }
}
