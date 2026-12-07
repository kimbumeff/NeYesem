import NeYesemCore
import StoreKit
import SwiftUI

/// Honest paywall: what Premium adds, what stays free, real App Store prices, restore and
/// the auto-renewal disclosure. Present as a sheet: `.sheet(isPresented:) { PaywallView() }`.
struct PaywallView: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(\.dismiss) private var dismiss
    @State private var selectedProductID: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    if subscriptions.isPremium {
                        PremiumActiveCard()
                    } else {
                        PaywallFeatureList()
                        PaywallFreeList()
                        plans
                    }
                    PaywallLegalFooter()
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .paperBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                        .accessibilityIdentifier("paywall_close")
                }
            }
            .alert(
                "Premium",
                isPresented: Binding(
                    get: { subscriptions.message != nil },
                    set: { if !$0 { subscriptions.message = nil } }
                ),
                actions: { Button("Tamam", role: .cancel) {} },
                message: { Text(subscriptions.message ?? "") }
            )
        }
        .accessibilityIdentifier("paywall_view")
        .task {
            if subscriptions.products.isEmpty {
                await subscriptions.loadProducts()
            }
            if selectedProductID == nil {
                selectedProductID = subscriptions.products.first?.id
            }
        }
        .onChange(of: subscriptions.products.map(\.id)) { _, ids in
            if selectedProductID == nil || !ids.contains(selectedProductID ?? "") {
                selectedProductID = ids.first
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("PREMIUM")
                .font(.eyebrow)
                .tracking(0.6)
                .foregroundStyle(Color.tomato)
            Text("Dolabını fotoğrafla doldur, tarifini Şef'e yazdır")
                .font(.display(30))
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("Ne Yesem? ücretsiz kalıyor. Premium, AI özelliklerini ay boyunca dert etmeden kullanmak isteyenler için.")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Plans

    @ViewBuilder
    private var plans: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Plan seç")
            if !subscriptions.isEnabled {
                PaywallNotice(text: "Satın alma bu sürümde kapalı.")
            } else {
                switch subscriptions.productsState {
                case .idle, .loading:
                    ProgressView("Fiyatlar yükleniyor…")
                        .frame(maxWidth: .infinity, minHeight: 120)
                case .failed:
                    productsFailed
                case .loaded:
                    productOptions
                }
            }
        }
    }

    private var productsFailed: some View {
        VStack(alignment: .leading, spacing: 12) {
            PaywallNotice(text: "Abonelik seçeneklerini şu anda yükleyemedik. İnternet bağlantını kontrol edip tekrar dene.")
            Button("Tekrar dene") {
                Task { await subscriptions.loadProducts() }
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityIdentifier("paywall_retry")
        }
    }

    private var productOptions: some View {
        VStack(spacing: 10) {
            ForEach(subscriptions.products, id: \.id) { product in
                Button {
                    selectedProductID = product.id
                } label: {
                    PlanOptionRow(product: product, isSelected: product.id == selectedProductID)
                }
                .buttonStyle(PressableCardStyle())
                .accessibilityAddTraits(product.id == selectedProductID ? .isSelected : [])
            }

            Button {
                guard let product = selectedProduct else { return }
                Task {
                    if await subscriptions.purchase(product) {
                        dismiss()
                    }
                }
            } label: {
                if subscriptions.isPurchasing {
                    ProgressView().tint(Color.paper)
                } else {
                    Text(purchaseTitle)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(selectedProduct == nil || subscriptions.isPurchasing || subscriptions.isRestoring)
            .padding(.top, 6)
            .accessibilityIdentifier("paywall_purchase")

            Text("İstediğin zaman App Store ayarlarından iptal edebilirsin.")
                .font(.footnote)
                .foregroundStyle(Color.inkSoft)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
        }
    }

    private var selectedProduct: Product? {
        subscriptions.products.first { $0.id == selectedProductID }
    }

    private var purchaseTitle: String {
        guard let product = selectedProduct else { return "Premium'a geç" }
        return "Premium'a geç · \(product.displayPrice)\(product.periodSuffix)"
    }
}

// MARK: - Pieces

/// One selectable subscription option. Prices come from StoreKit only.
private struct PlanOptionRow: View {
    let product: Product
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                .font(.title3)
                .foregroundStyle(isSelected ? Color.tomato : Color.inkSoft)
            VStack(alignment: .leading, spacing: 3) {
                Text(product.planTitle)
                    .font(.display(19))
                    .foregroundStyle(Color.ink)
                if let detail = product.monthlyEquivalentText {
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(Color.inkSoft)
                }
            }
            Spacer(minLength: 8)
            Text("\(product.displayPrice)\(product.periodSuffix)")
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(Color.ink)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .strokeBorder(Color.tomato, lineWidth: isSelected ? 2 : 0)
        )
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private struct PaywallFeatureList: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeading(title: "Premium ile")
            PaywallBullet(
                symbol: "camera.viewfinder",
                title: AIFeature.photoScan.premiumTitle,
                text: "Buzdolabının ya da market poşetinin fotoğrafını çek, ürünler listeye gelsin. Sen onaylamadan hiçbir şey eklenmez."
            )
            PaywallBullet(
                symbol: "frying.pan",
                title: AIFeature.chef.premiumTitle,
                text: "Elindeki malzemelere, alerjilerine ve vaktine göre sana özel tarif."
            )
            PaywallBullet(
                symbol: "infinity",
                title: "Sınır derdi yok",
                text: "Aylık ücretsiz hak sayısı yerine dilediğin kadar kullan (adil kullanım: her biri için ayda \(UsageLimits.standard.limit(for: .photoScan, tier: .premium)))."
            )
        }
        .padding(18)
        .cardSurface()
    }
}

private struct PaywallFreeList: View {
    private let freeFeatures = ["Dolabım ve manuel ekleme", "Tarif keşfi ve favoriler", "Alışveriş listesi", "Ev grubu"]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: "Ücretsiz kalanlar")
            ForEach(freeFeatures, id: \.self) { feature in
                Label(feature, systemImage: "checkmark")
                    .font(.subheadline)
                    .foregroundStyle(Color.ink)
                    .labelStyle(OliveCheckLabelStyle())
            }
            Text("Ücretsiz planda her ay \(UsageLimits.standard.limit(for: .photoScan, tier: .free)) fotoğraf tarama ve \(UsageLimits.standard.limit(for: .chef, tier: .free)) AI Şef tarifi de var.")
                .font(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
    }
}

private struct OliveCheckLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.icon
                .font(.footnote.weight(.bold))
                .foregroundStyle(Color.olive)
            configuration.title
        }
    }
}

private struct PaywallBullet: View {
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Color.tomato)
                .frame(width: 28, height: 28)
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

private struct PaywallNotice: View {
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

private struct PremiumActiveCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Premium açık", systemImage: "checkmark.seal.fill")
                .font(.headline)
                .foregroundStyle(Color.olive)
            Text("AI fotoğraf tarama ve AI Şef'i dilediğin kadar kullanabilirsin. Adil kullanım için her biri ayda \(UsageLimits.standard.limit(for: .chef, tier: .premium)) kullanımla sınırlı; bu sınıra ulaştıysan ay başında yenilenir.")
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
private struct PaywallLegalFooter: View {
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
                        Text("Satın alımları geri yükle")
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

            HStack(spacing: 18) {
                Link("Kullanım Koşulları", destination: PremiumConfig.termsURL)
                Link("Gizlilik Politikası", destination: PremiumConfig.privacyURL)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color.ink)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
}

// MARK: - Display helpers

extension AIFeature {
    /// Turkish name of the AI feature in premium/usage screens.
    var premiumTitle: String {
        switch self {
        case .photoScan: return "AI fotoğraf tarama"
        case .chef: return "AI Şef"
        }
    }
}

extension Product {
    /// "Yıllık" / "Aylık", falling back to the App Store display name.
    var planTitle: String {
        switch subscription?.subscriptionPeriod.unit {
        case .year?: return "Yıllık"
        case .month?: return "Aylık"
        default: return displayName
        }
    }

    /// " / ay", " / yıl" after the price.
    var periodSuffix: String {
        guard let period = subscription?.subscriptionPeriod, period.value == 1 else { return "" }
        switch period.unit {
        case .year: return " / yıl"
        case .month: return " / ay"
        case .week: return " / hafta"
        case .day: return " / gün"
        @unknown default: return ""
        }
    }

    /// For yearly plans: "Aylık yaklaşık 33,33 ₺" in the App Store's currency format.
    var monthlyEquivalentText: String? {
        guard let period = subscription?.subscriptionPeriod, period.unit == .year, period.value == 1 else { return nil }
        let monthly = price / 12
        return "Aylık yaklaşık \(monthly.formatted(priceFormatStyle))"
    }
}
