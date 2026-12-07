import NeYesemCore
import StoreKit
import SwiftUI

/// Honest paywall: what Premium adds, what stays free, real App Store prices, restore and
/// the auto-renewal disclosure. Present as a sheet: `.sheet(isPresented:) { PaywallView() }`.
///
/// When StoreKit returns no products (not yet created in App Store Connect, offline, …) the
/// plan area shows a friendly "Premium çok yakında" card with a retry instead of an empty screen.
struct PaywallView: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(\.dismiss) private var dismiss
    @State private var selectedProductID: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    PaywallHero(isPremium: subscriptions.isPremium)
                    if subscriptions.isPremium {
                        PremiumActiveCard()
                    } else {
                        PaywallFeatureList()
                        plans
                        PaywallFreeList()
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
                selectedProductID = defaultProductID(in: subscriptions.products.map(\.id))
            }
        }
        .onChange(of: subscriptions.products.map(\.id)) { _, ids in
            if selectedProductID == nil || !ids.contains(selectedProductID ?? "") {
                selectedProductID = defaultProductID(in: ids)
            }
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
                    PlanPlaceholderList()
                case .failed:
                    PremiumComingSoonCard {
                        Task { await subscriptions.loadProducts() }
                    }
                case .loaded:
                    if subscriptions.products.isEmpty {
                        PremiumComingSoonCard {
                            Task { await subscriptions.loadProducts() }
                        }
                    } else {
                        productOptions
                    }
                }
            }
        }
    }

    private var productOptions: some View {
        VStack(spacing: 10) {
            ForEach(subscriptions.products, id: \.id) { product in
                Button {
                    selectedProductID = product.id
                } label: {
                    PlanOptionRow(
                        product: product,
                        isSelected: product.id == selectedProductID,
                        badge: badge(for: product)
                    )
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
                    ProgressView().tint(Color.onTomato)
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

    /// The yearly plan is preselected when it exists (it is the better deal), else the first one.
    private func defaultProductID(in ids: [String]) -> String? {
        ids.contains(PremiumConfig.yearlyProductID) ? PremiumConfig.yearlyProductID : ids.first
    }

    /// "En avantajlı" (with the real saving when both plans loaded) on the yearly plan only.
    private func badge(for product: Product) -> String? {
        guard product.id == PremiumConfig.yearlyProductID else { return nil }
        let monthly = subscriptions.products.first { $0.id == PremiumConfig.monthlyProductID }
        guard let saving = monthly.flatMap({ product.savingPercent(comparedToMonthly: $0) }) else { return "En avantajlı" }
        return "En avantajlı · %\(saving) tasarruf"
    }
}

// MARK: - Display helpers

extension AIFeature {
    /// Turkish name of the AI feature in premium/usage screens.
    var premiumTitle: String {
        switch self {
        case .photoScan: return "AI fotoğraf tarama"
        case .chef: return "AI Şef"
        case .receiptScan: return "Fiş okuma"
        case .recipeImport: return "Tarif içe aktarma"
        case .mealPlan: return "Haftalık menü"
        case .chefChat: return "Şefe sor"
        case .dishAnalysis: return "Tabak analizi"
        }
    }

    /// SF Symbol for the feature in premium/usage screens.
    var premiumSymbol: String {
        switch self {
        case .photoScan: return "camera.viewfinder"
        case .chef: return "frying.pan"
        case .receiptScan: return "doc.text.viewfinder"
        case .recipeImport: return "square.and.arrow.down"
        case .mealPlan: return "calendar"
        case .chefChat: return "bubble.left.and.bubble.right"
        case .dishAnalysis: return "chart.pie"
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

    /// Whole-percent saving of this yearly plan over twelve months of `monthly`;
    /// `nil` when either period is not a single year/month or there is no real saving.
    func savingPercent(comparedToMonthly monthly: Product) -> Int? {
        guard let period = subscription?.subscriptionPeriod, period.unit == .year, period.value == 1,
              let monthlyPeriod = monthly.subscription?.subscriptionPeriod,
              monthlyPeriod.unit == .month, monthlyPeriod.value == 1 else { return nil }
        let yearOfMonthly = NSDecimalNumber(decimal: monthly.price * 12).doubleValue
        let yearly = NSDecimalNumber(decimal: price).doubleValue
        guard yearOfMonthly > 0, yearly < yearOfMonthly else { return nil }
        let percent = Int(((1 - yearly / yearOfMonthly) * 100).rounded(.down))
        return percent > 0 ? percent : nil
    }
}
