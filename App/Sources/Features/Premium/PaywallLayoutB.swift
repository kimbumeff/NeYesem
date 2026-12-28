import NeYesemCore
import StoreKit
import SwiftUI

// MARK: - Variant B

/// Plated paywall (A/B variant `.b`): an edge-to-edge row of plates, headline, plan options,
/// every Premium AI feature with its honest free / fair-use numbers as a ruled table, what stays
/// free, legal footer; purchase in the bottom bar. Same pieces as variant A.
struct PaywallLayoutB: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @Binding private var selectedProductID: String?
    private let limits: UsageLimits
    private let purchase: (Product) -> Void

    private static let sceneAssets = ["recipe-mercimek-corbasi", "recipe-menemen", "recipe-kisir"]
    private static let sceneTitles = ["Mercimek", "Menemen", "Kısır"]

    init(selectedProductID: Binding<String?>, limits: UsageLimits, purchase: @escaping (Product) -> Void) {
        _selectedProductID = selectedProductID
        self.limits = limits
        self.purchase = purchase
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.sectionGap) {
                VStack(alignment: .leading, spacing: Space.s6) {
                    PaywallTableScene(assets: Self.sceneAssets, titles: Self.sceneTitles)
                    PaywallHeadline(
                        title: subscriptions.isPremium
                            ? String(appLocalized: "Premium seninle, afiyet olsun")
                            : String(appLocalized: "Dolabındakiler, Şef'in elinde lezzete dönüşsün"),
                        message: String(appLocalized: "Ne Yesem? ücretsiz. Premium ile tarama, Şef, haftalık menü ve tabak analizi için daha fazla aylık hak kazanırsın."),
                        identifier: "paywall_variant_b"
                    )
                }
                if subscriptions.isPremium {
                    PremiumActiveCard(limits: limits)
                } else {
                    plans
                    PaywallBenefitList(limits: limits)
                    PaywallFreeList(limits: limits)
                }
                PaywallLegalFooter()
            }
            .screenMargin()
            .padding(.vertical, Space.s4)
        }
        .readableContentWidth()
        .paperBackground()
        .modifier(PaywallBottomBar(product: selectedProduct, purchase: purchase))
    }

    private var plans: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(appLocalized: "Planını seç"))
            PaywallPlanStates {
                PaywallPlanList(selectedProductID: $selectedProductID)
            }
        }
    }

    private var selectedProduct: Product? {
        subscriptions.products.first { $0.id == selectedProductID }
    }
}

// MARK: - Benefits

/// Every gated AI feature with what it does and the honest monthly numbers per plan.
struct PaywallBenefitList: View {
    let limits: UsageLimits

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(appLocalized: "Premium'da neler var?"), variant: .inline)
            PaywallCard {
                ForEach(AIFeature.allCases, id: \.self) { feature in
                    PaywallRuledRow(
                        symbol: feature.premiumSymbol,
                        title: feature.premiumTitle,
                        text: PaywallBenefitText.summary(for: feature),
                        quota: PaywallBenefitText.comparison(for: feature, limits: limits),
                        showsRule: feature != AIFeature.allCases.last
                    )
                }
            }
            Text("Fotoğraf tarama, fiş okuma ve tabak analizi aynı aylık hakkı paylaşır. Premium'da da adil kullanım için aylık bir üst sınır var; tüm haklar her ayın başında yenilenir.")
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("paywall_benefits")
    }
}

enum PaywallBenefitText {
    /// Show the monthly comparison once, beside the first feature using this balance.
    static func comparison(for feature: AIFeature, limits: UsageLimits) -> String? {
        let pool = limits.pool(of: feature)
        guard AIFeature.allCases.first(where: { pool.contains($0) }) == feature else { return nil }
        return quota(free: limits.limit(for: feature, tier: .free),
                     premium: limits.limit(for: feature, tier: .premium))
    }

    static func quota(free: Int, premium: Int) -> String {
        let freeText: String = free > 0 ? String(appLocalized: "Ücretsiz: ayda \(free)") : String(appLocalized: "Yalnızca Premium")
        return String(appLocalized: "\(freeText) · Premium: ayda \(premium)")
    }

    static func summary(for feature: AIFeature) -> String {
        switch feature {
        case .photoScan:
            return String(appLocalized: "Buzdolabının ya da market poşetinin fotoğrafını çek, ürünler listeye gelsin. Sen onaylamadan hiçbir şey eklenmez.")
        case .chef:
            return String(appLocalized: "Elindeki malzemelere, alerjilerine ve vaktine göre sana özel tarif.")
        case .receiptScan:
            return String(appLocalized: "Market fişini okut, aldıkların dolabına eklensin.")
        case .recipeImport:
            return String(appLocalized: "Beğendiğin tarifleri kendi tarif kitabına aktar.")
        case .mealPlan:
            return String(appLocalized: "Dolabına ve damak tadına göre haftalık menü planla.")
        case .chefChat:
            return String(appLocalized: "Pişirirken aklına takılanı Şef'e sor: ikame, süre, püf noktası.")
        case .dishAnalysis:
            return String(appLocalized: "Tabağının fotoğrafını çek, besin değerlerine ve benzer tariflere göz at.")
        }
    }
}
