import NeYesemCore
import StoreKit
import SwiftUI

/// Honest paywall: what Premium adds, what stays free, real App Store prices (and the free
/// trial when the Apple ID can still redeem it), restore and the auto-renewal disclosure.
/// Present as a sheet: `.sheet(isPresented:) { PaywallView(source: "chef") }`.
///
/// The layout is an A/B test driven by Remote Config `paywall_variant` (`RemoteFlags.paywallVariant`):
/// `.a` is the calm layout, `.b` the plated layout (`PaywallLayoutB`); same components, different
/// order and headline (docs/design/screens/paywall.md). The variant is
/// frozen when the sheet opens and logged as `paywall_shown` with `source = "<source>.<variant>"`.
/// UI tests can force a layout with the launch arguments `-uiTesting -paywallVariant b`.
///
/// When StoreKit returns no products (not yet created in App Store Connect, offline, …) the
/// plan area shows a friendly "Planlar yüklenemedi" block with a retry instead of an empty screen.
/// A successful purchase does not close the sheet: it turns into "Premium açık" (+ success haptic).
struct PaywallView: View {
    /// Where the paywall was opened from ("chef", "scan", "profile", …); analytics only.
    let source: String

    @Environment(SubscriptionStore.self) private var subscriptions
    @Environment(AccountService.self) private var account
    @State private var linkChoice: PurchaseLink.Session?
    @Environment(RemoteFlags.self) private var flags
    @Environment(AppAnalytics.self) private var analytics
    @Environment(\.purchase) private var purchaseAction
    @Environment(\.dismiss) private var dismiss
    @State private var selectedProductID: String?
    @State private var prolongedWait = false
    private var storeBusy: Bool { subscriptions.isPurchasing || subscriptions.isRestoring }
    private var blockDismissal: Bool { storeBusy && !prolongedWait }
    /// Frozen on first appearance so a Remote Config activation never swaps the layout mid-view.
    @State private var shownVariant: PaywallVariant?

    init(source: String = "unknown") {
        self.source = source
    }

    var body: some View {
        NavigationStack {
            layout
                .safeAreaInset(edge: .top, spacing: 0) {
                    if let session = account.purchaseSession, !subscriptions.isPremium {
                        Toggle("Bu satın almayı doğrulanmış hesabıma bağla", isOn: Binding(
                            get: { linkChoice == session },
                            set: { linkChoice = $0 ? session : nil }
                        ))
                        .disabled(storeBusy)
                        .padding()
                        .accessibilityIdentifier("premium_link_opt_in")
                    }
                    if storeBusy && prolongedWait {
                        Text("Apple’dan yanıt bekleniyor. Bu ekranı kapatabilirsin. Sonucu Profil’den kontrol et.")
                            .typeStyle(.footnote)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("store_wait_message")
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.paper)
                    }
                }
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Kapat") { dismiss() }
                            .disabled(blockDismissal)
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
        .interactiveDismissDisabled(blockDismissal)
        .task(id: storeBusy) {
            prolongedWait = false
            guard storeBusy else { return }
            do { try await Task.sleep(for: .seconds(15)) } catch { return }
            guard storeBusy, !Task.isCancelled else { return }
            // Allow leaving our sheet, never cancel, grant or resubmit a transaction.
            prolongedWait = true
            #if targetEnvironment(simulator)
            signalStoreTest("waiting")
            #endif
        }
        .sensoryFeedback(.success, trigger: subscriptions.isPremium) { _, isPremium in isPremium }
        .task {
            if shownVariant == nil {
                let variant = resolvedVariant
                shownVariant = variant
                analytics.log(.paywallShown(source: "\(source).\(variant.rawValue)"))
            }
            if subscriptions.products.isEmpty {
                await subscriptions.loadProducts()
            }
            if selectedProductID == nil {
                selectedProductID = PaywallCopy.defaultProductID(in: subscriptions.products.map(\.id))
            }
        }
        .onChange(of: subscriptions.products.map(\.id)) { _, ids in
            if selectedProductID == nil || !ids.contains(selectedProductID ?? "") {
                selectedProductID = PaywallCopy.defaultProductID(in: ids)
            }
        }
    }

    @ViewBuilder
    private var layout: some View {
        switch shownVariant ?? resolvedVariant {
        case .a:
            PaywallLayoutA(
                selectedProductID: $selectedProductID,
                limits: flags.usageLimits,
                purchase: { product in purchase(product) }
            )
        case .b:
            PaywallLayoutB(
                selectedProductID: $selectedProductID,
                limits: flags.usageLimits,
                purchase: { product in purchase(product) }
            )
        }
    }

    /// Remote Config value, or the `-paywallVariant` launch argument under `-uiTesting`.
    private var resolvedVariant: PaywallVariant {
        if ProcessInfo.processInfo.arguments.contains("-uiTesting"),
           let raw = UserDefaults.standard.string(forKey: "paywallVariant"),
           let forced = PaywallVariant(rawValue: raw.lowercased()) {
            return forced
        }
        return flags.paywallVariant
    }

    #if targetEnvironment(simulator)
    // A signal, never an entitlement. No account, product or transaction data leaves the app.
    private func signalStoreTest(_ phase: String) {
        guard ProcessInfo.processInfo.arguments.contains("-localStoreKitTest") else { return }
        let name = "com.neyesem.uitest.checkout." + phase
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                             CFNotificationName(rawValue: name as CFString), nil, nil, true)
    }
    #endif

    private func purchase(_ product: Product) {
        #if targetEnvironment(simulator)
        signalStoreTest("started")
        #endif
        let variant = (shownVariant ?? resolvedVariant).rawValue
        let selectedLink = linkChoice
        guard selectedLink == nil || selectedLink == account.purchaseSession else {
            linkChoice = nil
            subscriptions.message = String(appLocalized: "Hesap değişti. Bağlama tercihini yeniden seç.")
            return
        }
        analytics.log(.purchaseStarted(product: product.id, variant: variant))
        Task {
            #if targetEnvironment(simulator)
            defer { signalStoreTest("settled") }
            #endif
            if await subscriptions.purchase(product, using: { item in
                #if targetEnvironment(simulator)
                defer { signalStoreTest("returned") }
                if ProcessInfo.processInfo.arguments.contains("-localStoreKitTest"),
                   ProcessInfo.processInfo.arguments.contains("-uiTesting"),
                   ProcessInfo.processInfo.arguments.contains("-simulateDelayedCheckout") {
                    try await Task.sleep(for: .seconds(180))
                    return .userCancelled
                }
                #endif
                if let session = selectedLink {
                    let binding = try await PurchaseLink.begin(session, account: account)
                    guard !subscriptions.isPremium, !subscriptions.isRestoring else { throw PurchaseLink.Failure.unavailable }
                    return try await PurchaseLink.checkout(product: item, action: purchaseAction,
                                                          binding: binding, current: { account.purchaseSession })
                }
                return try await purchaseAction(item)
            }) {
                analytics.log(.purchaseSucceeded(product: product.id, variant: variant))
                if let session = selectedLink, account.purchaseSession == session {
                    let synced = await PurchaseLink.recover(session, account: account)
                    if !synced && account.purchaseSession == session {
                        subscriptions.message = String(appLocalized: "Cihazdaki Premium hakkın korunuyor. Bulut hakkı doğrulanamadı.")
                    }
                }
            }
        }
    }
}

// MARK: - Variant A

/// The calm layout: headline with a small plate cut by the edge, three highlights, what stays
/// free, then the plans right above the bottom bar, legal footer.
struct PaywallLayoutA: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @Binding private var selectedProductID: String?
    private let limits: UsageLimits
    private let purchase: (Product) -> Void

    /// Plates of the hero scene (different dishes from layout B).
    private static let sceneAssets = ["recipe-karniyarik", "recipe-manti", "recipe-sigara-boregi"]
    private static let sceneTitles = ["Karnıyarık", "Mantı", "Sigara böreği"]

    init(selectedProductID: Binding<String?>, limits: UsageLimits, purchase: @escaping (Product) -> Void) {
        _selectedProductID = selectedProductID
        self.limits = limits
        self.purchase = purchase
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.sectionGap) {
                headline
                if subscriptions.isPremium {
                    PremiumActiveCard(limits: limits)
                } else {
                    PaywallFeatureList(limits: limits)
                    PaywallFreeList(limits: limits)
                    plans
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

    private var headline: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            if !subscriptions.isPremium {
                PaywallTableScene(assets: Self.sceneAssets, titles: Self.sceneTitles, plateFraction: 0.42)
            }
            PaywallHeadline(
                title: subscriptions.isPremium
                    ? String(appLocalized: "Premium seninle")
                    : String(appLocalized: "Dolabını fotoğrafla doldur, tarifini Şef'e yazdır"),
                message: String(appLocalized: "Ne Yesem? ücretsiz kalıyor. Premium, AI özelliklerini ay boyunca dert etmeden kullanmak isteyenler için."),
                identifier: "paywall_variant_a"
            )
        }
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

// MARK: - Display helpers

extension AIFeature {
    /// SF Symbol for the feature's icon disc on the paywall.
    var premiumSymbol: String {
        switch self {
        case .photoScan: return "camera"
        case .chef: return "frying.pan"
        case .receiptScan: return "doc.text.viewfinder"
        case .recipeImport: return "link"
        case .mealPlan: return "calendar"
        case .chefChat: return "bubble.left.and.bubble.right"
        case .dishAnalysis: return "fork.knife"
        }
    }

    /// Turkish name of the AI feature in premium/usage screens.
    var premiumTitle: String {
        switch self {
        case .photoScan: return String(appLocalized: "AI fotoğraf tarama")
        case .chef: return String(appLocalized: "AI Şef")
        case .receiptScan: return String(appLocalized: "Fiş okuma")
        case .recipeImport: return String(appLocalized: "Tarif içe aktarma")
        case .mealPlan: return String(appLocalized: "Haftalık menü")
        case .chefChat: return String(appLocalized: "Şef'e sor")
        case .dishAnalysis: return String(appLocalized: "Tabak analizi")
        }
    }
}

extension Product {
    /// "Yıllık" / "Aylık", falling back to the App Store display name.
    var planTitle: String {
        switch subscription?.subscriptionPeriod.unit {
        case .year?: return String(appLocalized: "Yıllık")
        case .month?: return String(appLocalized: "Aylık")
        default: return displayName
        }
    }

    /// " / ay", " / yıl" after the price.
    var periodSuffix: String {
        guard let period = subscription?.subscriptionPeriod, period.value == 1 else { return "" }
        switch period.unit {
        case .year: return String(appLocalized: " / yıl")
        case .month: return String(appLocalized: " / ay")
        case .week: return String(appLocalized: " / hafta")
        case .day: return String(appLocalized: " / gün")
        @unknown default: return ""
        }
    }

    /// For yearly plans: "Aylık yaklaşık 33,33 ₺" in the App Store's currency format.
    var monthlyEquivalentText: String? {
        guard let period = subscription?.subscriptionPeriod, period.unit == .year, period.value == 1 else { return nil }
        let monthly = price / 12
        return String(appLocalized: "Aylık yaklaşık \(monthly.formatted(priceFormatStyle))")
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
