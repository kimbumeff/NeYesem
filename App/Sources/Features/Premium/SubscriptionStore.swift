import Foundation
import Observation
import os
import StoreKit

/// App Store configuration for Premium. Product ids live only here; prices always come from
/// StoreKit (`Product.displayPrice`), never from code.
enum PremiumConfig {
    static let monthlyProductID = "com.neyesem.premium.monthly"
    static let yearlyProductID = "com.neyesem.premium.yearly"
    /// Display order on the paywall.
    static let productIDs: [String] = [yearlyProductID, monthlyProductID]
    /// Subscription group reference name in App Store Connect / NeYesem.storekit.
    static let subscriptionGroupName = "Ne Yesem Premium"

    /// Public site (GitHub Pages, sources in `site/`, deployed by `.github/workflows/pages.yml`).
    static let websiteURL = URL(string: "https://kimbumeff.github.io/NeYesem/")!
    /// Terms of Use incl. subscription terms; references Apple's standard EULA.
    static let termsURL = URL(string: "https://kimbumeff.github.io/NeYesem/kosullar.html")!
    /// Privacy Policy / KVKK aydınlatma metni. Must match App Store Connect's Privacy Policy URL.
    static let privacyURL = URL(string: "https://kimbumeff.github.io/NeYesem/gizlilik.html")!
    /// Support / FAQ page. Must match App Store Connect's Support URL.
    static let supportURL = URL(string: "https://kimbumeff.github.io/NeYesem/destek.html")!
    /// Public "how to delete your account and data" page.
    static let accountDeletionURL = URL(string: "https://kimbumeff.github.io/NeYesem/hesap-silme.html")!
    /// Apple's Standard Licensed Application EULA (applies since no custom EULA is set).
    static let appleEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
}

/// Premium state from StoreKit 2. Entitlement = a verified (JWS checked by StoreKit), unrevoked,
/// unexpired transaction for one of `PremiumConfig.productIDs` in `Transaction.currentEntitlements`.
@MainActor
@Observable
final class SubscriptionStore {
    enum ProductsState: Equatable {
        case idle
        case loading
        case loaded
        /// Products could not be fetched (offline, not configured in App Store Connect, …).
        case failed
    }

    /// `false` in UI tests and previews: no StoreKit calls, never premium.
    let isEnabled: Bool
    /// Premium products in `PremiumConfig.productIDs` order.
    private(set) var products: [Product] = []
    private(set) var productsState: ProductsState = .idle
    private(set) var isPremium = false
    /// The product that currently grants premium.
    private(set) var activeProductID: String?
    /// End of the current paid period (renews unless cancelled).
    private(set) var currentPeriodEnd: Date?
    private(set) var isPurchasing = false
    private(set) var isRestoring = false
    /// Products whose introductory free trial this Apple ID can still redeem (eligibility is
    /// per subscription group, so it turns `false` after any earlier subscription or trial).
    private(set) var trialEligibleProductIDs: Set<String> = []
    /// Turkish, user-facing result of the last purchase/restore; the UI clears it.
    var message: String?

    @ObservationIgnored private var updatesTask: Task<Void, Never>?
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private let logger = Logger(subsystem: "com.neyesem.app", category: "Subscription")

    init(isEnabled: Bool) {
        self.isEnabled = isEnabled
        if isEnabled {
            // Start immediately so renewals, refunds and Ask to Buy approvals are never missed.
            updatesTask = listenForTransactionUpdates()
        }
    }

    var activeProduct: Product? {
        products.first { $0.id == activeProductID }
    }

    /// Call once at launch (e.g. `.task { await subscriptions.start() }`). Safe to call again.
    func start() async {
        guard isEnabled, !hasStarted else { return }
        hasStarted = true
        await refreshEntitlements()
        await loadProducts()
    }

    func loadProducts() async {
        guard isEnabled, productsState != .loading else { return }
        productsState = .loading
        do {
            let fetched = try await Product.products(for: PremiumConfig.productIDs)
            let ordered = PremiumConfig.productIDs.compactMap { id in
                fetched.first { $0.id == id && $0.type == .autoRenewable }
            }
            products = ordered
            await refreshTrialEligibility()
            productsState = ordered.isEmpty ? .failed : .loaded
            if ordered.isEmpty {
                logger.error("No premium products returned for ids: \(PremiumConfig.productIDs.joined(separator: ","), privacy: .public)")
            }
        } catch {
            logger.error("Loading products failed: \(error.localizedDescription, privacy: .public)")
            productsState = .failed
        }
    }

    /// Returns `true` when the purchase unlocked premium right away.
    @discardableResult
    func purchase(_ product: Product) async -> Bool {
        guard isEnabled, !isPurchasing else { return false }
        isPurchasing = true
        defer { isPurchasing = false }

        let result: Product.PurchaseResult
        do {
            result = try await product.purchase()
        } catch {
            logger.error("Purchase failed for \(product.id, privacy: .public): \(error.localizedDescription, privacy: .public)")
            message = purchaseErrorMessage(error)
            return false
        }

        switch result {
        case let .success(verification):
            return await handlePurchased(verification)
        case .pending:
            logger.info("Purchase pending for \(product.id, privacy: .public)")
            message = String(appLocalized: "Satın alman onay bekliyor. Onaylandığında Premium kendiliğinden açılacak.")
            return false
        case .userCancelled:
            return false
        @unknown default:
            logger.error("Unknown purchase result for \(product.id, privacy: .public)")
            message = String(appLocalized: "Satın alma tamamlanamadı. Lütfen biraz sonra tekrar dene.")
            return false
        }
    }

    /// "Satın alımları geri yükle": syncs with the App Store (may ask for the Apple ID password).
    func restorePurchases() async {
        guard isEnabled, !isRestoring else { return }
        isRestoring = true
        defer { isRestoring = false }
        do {
            try await AppStore.sync()
        } catch {
            if let storeError = error as? StoreKitError, case .userCancelled = storeError { return }
            logger.error("AppStore.sync failed: \(error.localizedDescription, privacy: .public)")
            message = String(appLocalized: "Satın alımlar şu anda geri yüklenemedi. İnternet bağlantını kontrol edip tekrar dene.")
            return
        }
        await refreshEntitlements()
        message = isPremium
            ? String(appLocalized: "Premium aboneliğin geri yüklendi.")
            : String(appLocalized: "Bu Apple hesabında etkin bir Premium abonelik bulamadık.")
    }

    /// Recomputes `isPremium` from the verified current entitlements.
    func refreshEntitlements() async {
        guard isEnabled else { return }
        var activeID: String?
        var periodEnd: Date?
        var active: Transaction?
        for await verification in Transaction.currentEntitlements {
            guard case let .verified(transaction) = verification else {
                logUnverified(verification)
                continue
            }
            guard grantsPremium(transaction) else { continue }
            if activeID == nil || (transaction.expirationDate ?? .distantPast) > (periodEnd ?? .distantPast) {
                activeID = transaction.productID
                periodEnd = transaction.expirationDate
                active = transaction
            }
        }
        var isTrial = false
        if let active { isTrial = await Self.isRenewingFreeTrial(active) }
        activeProductID = activeID
        currentPeriodEnd = periodEnd
        isPremium = activeID != nil
        await TrialEndReminder.update(trialEnd: isTrial ? periodEnd : nil)
        await refreshTrialEligibility()
    }

    /// True only for a free trial (not a paid introductory price) that will turn into a paid
    /// subscription: the trial-end reminder would be wrong for anyone else.
    private static func isRenewingFreeTrial(_ transaction: Transaction) async -> Bool {
        let isFree: Bool
        if #available(iOS 17.2, *) {
            isFree = transaction.offer?.paymentMode == .freeTrial
        } else {
            isFree = transaction.offerType == .introductory
        }
        guard isFree else { return false }
        guard let status = await transaction.subscriptionStatus,
              case let .verified(renewal) = status.renewalInfo else { return false }
        return renewal.willAutoRenew
    }

    /// The free trial to advertise for `product`: only when the product has one in App Store
    /// Connect / NeYesem.storekit and this Apple ID is still eligible for it.
    func freeTrial(for product: Product) -> Product.SubscriptionOffer? {
        guard trialEligibleProductIDs.contains(product.id) else { return nil }
        return product.freeTrialOffer
    }

    // MARK: - Private

    private func refreshTrialEligibility() async {
        var eligible: Set<String> = []
        for product in products where product.freeTrialOffer != nil {
            guard let subscription = product.subscription else { continue }
            let isEligible = await subscription.isEligibleForIntroOffer
            if isEligible {
                eligible.insert(product.id)
            }
        }
        trialEligibleProductIDs = eligible
    }

    private func listenForTransactionUpdates() -> Task<Void, Never> {
        Task { [weak self] in
            for await verification in Transaction.updates {
                guard let self else { return }
                await self.handleUpdate(verification)
            }
        }
    }

    private func handleUpdate(_ verification: VerificationResult<Transaction>) async {
        guard case let .verified(transaction) = verification else {
            logUnverified(verification)
            return
        }
        // Finish after the entitlement is reflected; renewals, refunds and approved
        // Ask to Buy purchases all arrive here.
        await refreshEntitlements()
        await transaction.finish()
        logger.info("Transaction update handled for \(transaction.productID, privacy: .public)")
    }

    private func handlePurchased(_ verification: VerificationResult<Transaction>) async -> Bool {
        switch verification {
        case let .verified(transaction):
            await refreshEntitlements()
            await transaction.finish()
            if !isPremium {
                logger.error("Verified purchase did not grant premium: \(transaction.productID, privacy: .public)")
                message = String(appLocalized: "Satın alma alındı ama Premium henüz açılmadı. Biraz sonra \"Satın alımları geri yükle\"yi dene.")
            }
            return isPremium
        case .unverified:
            logUnverified(verification)
            message = String(appLocalized: "Satın alma doğrulanamadı, bu yüzden Premium açılmadı. Ücret alındıysa \"Satın alımları geri yükle\"yi dene.")
            return false
        }
    }

    private func grantsPremium(_ transaction: Transaction) -> Bool {
        guard PremiumConfig.productIDs.contains(transaction.productID) else { return false }
        guard transaction.revocationDate == nil, !transaction.isUpgraded else { return false }
        if let expiration = transaction.expirationDate, expiration <= Date() { return false }
        return true
    }

    private func logUnverified(_ verification: VerificationResult<Transaction>) {
        if case let .unverified(transaction, error) = verification {
            logger.error("Unverified transaction for \(transaction.productID, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Turkish, user-facing text for a thrown purchase error; `nil` when the user simply cancelled.
    private func purchaseErrorMessage(_ error: Error) -> String? {
        if let storeError = error as? StoreKitError {
            switch storeError {
            case .userCancelled:
                return nil
            case .networkError:
                return String(appLocalized: "İnternet bağlantısı yok gibi görünüyor. Bağlantını kontrol edip tekrar dene.")
            case .notAvailableInStorefront:
                return String(appLocalized: "Premium, bu ülkenin App Store'unda henüz satışta değil.")
            default:
                break
            }
        }
        if let purchaseError = error as? Product.PurchaseError {
            switch purchaseError {
            case .purchaseNotAllowed:
                return String(appLocalized: "Bu cihazda satın alma kapalı. Ekran Süresi ayarlarındaki kısıtlamaları kontrol edebilirsin.")
            case .productUnavailable:
                return String(appLocalized: "Bu abonelik şu anda satın alınamıyor. Premium çok yakında; lütfen daha sonra tekrar dene.")
            default:
                break
            }
        }
        return String(appLocalized: "Satın alma tamamlanamadı. Lütfen biraz sonra tekrar dene.")
    }
}
