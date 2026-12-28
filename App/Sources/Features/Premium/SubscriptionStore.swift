import NeYesemCore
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
    static var termsURL: URL {
        ContentLocale.current == .en ? websiteURL.appendingPathComponent("en/terms.html")
            : URL(string: "https://kimbumeff.github.io/NeYesem/kosullar.html")!
    }
    /// Privacy Policy / KVKK aydınlatma metni. Must match App Store Connect's Privacy Policy URL.
    static var privacyURL: URL {
        ContentLocale.current == .en ? websiteURL.appendingPathComponent("en/privacy.html")
            : URL(string: "https://kimbumeff.github.io/NeYesem/gizlilik.html")!
    }
    /// Support / FAQ page. Must match App Store Connect's Support URL.
    static var supportURL: URL {
        ContentLocale.current == .en ? websiteURL.appendingPathComponent("en/support.html")
            : URL(string: "https://kimbumeff.github.io/NeYesem/destek.html")!
    }
    /// Public "how to delete your account and data" page.
    static var accountDeletionURL: URL {
        ContentLocale.current == .en ? websiteURL.appendingPathComponent("en/delete-account.html")
            : URL(string: "https://kimbumeff.github.io/NeYesem/hesap-silme.html")!
    }
    /// Apple's Standard Licensed Application EULA (applies since no custom EULA is set).
    static let appleEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
}

/// Premium state from StoreKit 2. Entitlement = a verified (JWS checked by StoreKit), unrevoked,
/// active transaction for one of `PremiumConfig.productIDs` in `Transaction.currentEntitlements`.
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
    private(set) var willAutoRenew: Bool?
    private(set) var isFreeTrial = false
    private(set) var inGracePeriod = false
    @ObservationIgnored private var expirationTask: Task<Void, Never>?
    private(set) var isPurchasing = false
    private(set) var isRestoring = false
    /// Products whose introductory free trial this Apple ID can still redeem (eligibility is
    /// per subscription group, so it turns `false` after any earlier subscription or trial).
    private(set) var trialEligibleProductIDs: Set<String> = []
    /// Turkish, user-facing result of the last purchase/restore; the UI clears it.
    var message: String?

    @ObservationIgnored private var benefitsTask: Task<Void, Never>?
    @ObservationIgnored private var updatesTask: Task<Void, Never>?
    // Invalidate a foreground snapshot that started before a purchase or refund arrived.
    @ObservationIgnored private var entitlementRevision = 0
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
            logger.error("Loading products failed: \(error.localizedDescription, privacy: .private)")
            productsState = .failed
        }
    }

    /// Returns `true` when the purchase unlocked premium right away.
    @discardableResult
    func purchase(_ product: Product, using purchaseAction: @MainActor (Product) async throws -> Product.PurchaseResult) async -> Bool {
        guard isEnabled, !isPurchasing, !isRestoring, !isPremium,
              productsState == .loaded, products.contains(where: { $0.id == product.id }) else { return false }
        message = nil
        isPurchasing = true
        defer { isPurchasing = false }

        let result: Product.PurchaseResult
        do {
            result = try await purchaseAction(product)
        } catch {
            let failure = error as NSError
            logger.error("Purchase failed for \(product.id, privacy: .public): \(failure.domain, privacy: .public) \(failure.code, privacy: .public)")
            if let purchaseError = error as? Product.PurchaseError, case .productUnavailable = purchaseError {
                // Require a fresh catalog and another explicit tap. Never retry a charge automatically.
                products = []
                productsState = .failed
            }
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
    func restorePurchases() async -> String? {
        guard isEnabled, !isRestoring, !isPurchasing else { return nil }
        isRestoring = true
        defer { isRestoring = false }
        do {
            try await AppStore.sync()
        } catch {
            if let storeError = error as? StoreKitError, case .userCancelled = storeError { return nil }
            logger.error("AppStore.sync failed: \(error.localizedDescription, privacy: .private)")
            return String(appLocalized: "Satın alımlar şu anda geri yüklenemedi. İnternet bağlantını kontrol edip tekrar dene.")
        }
        guard await refreshForResult() else {
            return String(appLocalized: "Apple abonelik durumunu doğrulayamadık. Lütfen biraz sonra tekrar dene.")
        }
        return isPremium
            ? String(appLocalized: "Premium aboneliğin geri yüklendi.")
            : String(appLocalized: "Bu Apple hesabında etkin bir Premium abonelik bulamadık.")
    }

    // This is a signal, not proof of a grant. Re-query signed current transactions.
    func renewalStatusChanged() async {
        guard isEnabled, isPremium, !isPurchasing, !isRestoring, !Task.isCancelled else { return }
        await refreshEntitlements()
    }

    // Apple can publish a renewal change after the management sheet closes.
    // A retry only re-reads signed state. Never sync, buy, or infer cancellation here.
    func refreshAfterManagement(
        wait: (Int) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }
    ) async {
        guard isEnabled, !isPurchasing, !isRestoring, !Task.isCancelled else { return }
        let originalPlan = activeProductID
        let originalRenewal = willAutoRenew
        func needsCheck() -> Bool {
            isPremium && activeProductID == originalPlan &&
                (willAutoRenew == originalRenewal || willAutoRenew == nil) &&
                !isPurchasing && !isRestoring && !Task.isCancelled
        }
        await refreshEntitlements()
        for delay in [2, 5] {
            guard needsCheck() else { return }
            do { try await wait(delay) } catch { return }
            guard needsCheck() else { return }
            await refreshEntitlements()
        }
    }

    /// Recomputes `isPremium` from the verified current entitlements.
    func refreshEntitlements() async {
        _ = await refreshForResult()
    }

    // A superseded refresh or an unverified result cannot confirm absence.
    private func refreshForResult() async -> Bool {
        guard isEnabled else { return false }
        var unverified = false
        entitlementRevision += 1
        let revision = entitlementRevision
        var candidates: [AccessPeriod] = []
        for await verification in Transaction.currentEntitlements {
            guard revision == entitlementRevision, !Task.isCancelled else { return false }
            guard case let .verified(transaction) = verification else {
                unverified = true
                logUnverified(verification)
                continue
            }
            if let period = await accessPeriod(for: transaction) { candidates.append(period) }
        }
        guard revision == entitlementRevision, !Task.isCancelled else { return false }
        // Recheck the clock after the final await. An expired candidate must not hide
        // another active plan, and a late response must never publish a stale grant.
        let now = Date()
        let best = candidates.filter { $0.until > now }.max { $0.until < $1.until }
        applyEntitlement(best?.transaction)
        await applyBenefits(best, revision: revision)
        return revision == entitlementRevision && !Task.isCancelled && (best != nil || !unverified)
    }

    private struct AccessPeriod {
        let transaction: Transaction
        let until: Date
        let autoRenew: Bool?
        let grace: Bool
    }

    // Called only with a StoreKit-verified transaction. A missing status cannot
    // extend its signed period. Grace needs matching verified renewal information.
    private func accessPeriod(for transaction: Transaction) async -> AccessPeriod? {
        guard isPremiumPlan(transaction), let end = transaction.expirationDate else { return nil }
        let status = await transaction.subscriptionStatus
        guard let status, case let .verified(current) = status.transaction,
              current.id == transaction.id, current.productID == transaction.productID,
              case let .verified(renewal) = status.renewalInfo else {
            return AccessPeriod(transaction: transaction, until: end, autoRenew: nil, grace: false)
        }
        guard isPremiumPlan(current), let currentEnd = current.expirationDate,
              status.state != .expired, status.state != .revoked,
              status.state != .inBillingRetryPeriod else { return nil }
        if status.state == .inGracePeriod {
            guard let deadline = renewal.gracePeriodExpirationDate else { return nil }
            return AccessPeriod(transaction: transaction, until: deadline, autoRenew: renewal.willAutoRenew, grace: true)
        }
        return AccessPeriod(transaction: transaction, until: min(end, currentEnd),
                            autoRenew: renewal.willAutoRenew, grace: false)
    }

    private func applyEntitlement(_ active: Transaction?) {
        benefitsTask?.cancel()
        expirationTask?.cancel()
        activeProductID = active?.productID
        currentPeriodEnd = active?.expirationDate
        isPremium = active != nil
        willAutoRenew = nil
        inGracePeriod = false
        if #available(iOS 17.2, *) {
            isFreeTrial = active?.offer?.paymentMode == .freeTrial
        } else {
            isFreeTrial = false
        }
        scheduleRefresh(at: currentPeriodEnd)
    }

    // Re-query StoreKit while the app stays open. Do not revoke a valid billing grace period.
    private func scheduleRefresh(at end: Date?) {
        guard let end, end > Date() else { return }
        expirationTask?.cancel()
        expirationTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(1, end.timeIntervalSinceNow + 1)))
            guard !Task.isCancelled, let self else { return }
            self.expirationTask = nil
            await self.refreshEntitlements()
        }
    }

    private func applyBenefits(_ period: AccessPeriod?, revision: Int) async {
        guard revision == entitlementRevision, !Task.isCancelled else { return }
        willAutoRenew = period?.autoRenew
        inGracePeriod = period?.grace ?? false
        if let period, period.grace || period.until != period.transaction.expirationDate {
            scheduleRefresh(at: period.until)
        }
        let remind = isFreeTrial && willAutoRenew == true && !inGracePeriod
        await TrialEndReminder.update(trialEnd: remind ? currentPeriodEnd : nil)
        guard revision == entitlementRevision, !Task.isCancelled else { return }
        await refreshTrialEligibility()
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
        guard !Task.isCancelled else { return }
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
        _ = await deliver(transaction)
    }

    /// Both immediate purchases and delayed approvals arrive verified. Deliver before finish,
    /// without depending on a second, potentially older currentEntitlements snapshot.
    private func deliver(_ transaction: Transaction) async -> Bool {
        guard PremiumConfig.productIDs.contains(transaction.productID) else { return false }
        guard isPremiumPlan(transaction), let end = transaction.expirationDate, end > Date() else {
            // A refund, upgrade or expired renewal is not a new grant.
            await refreshEntitlements()
            await transaction.finish()
            return false
        }
        entitlementRevision += 1
        let revision = entitlementRevision
        applyEntitlement(transaction)
        await transaction.finish()
        guard revision == entitlementRevision else { return isPremium }
        // Delivery and finish are complete. Renewal metadata, notification settings and
        // introductory eligibility must not keep the purchase sheet locked.
        benefitsTask = Task { [weak self] in
            guard let self, revision == self.entitlementRevision, !Task.isCancelled else { return }
            let period = await self.accessPeriod(for: transaction)
            guard revision == self.entitlementRevision, !Task.isCancelled else { return }
            if let period, period.until > Date() {
                await self.applyBenefits(period, revision: revision)
            } else {
                // The signed purchase was superseded. Reconcile any other valid plan.
                self.benefitsTask = nil
                await self.refreshEntitlements()
            }
        }
        return isPremium
    }

    private func handlePurchased(_ verification: VerificationResult<Transaction>) async -> Bool {
        switch verification {
        case let .verified(transaction):
            let delivered = await deliver(transaction)
            if !delivered && !isPremium {
                logger.error("Inactive purchase for \(transaction.productID, privacy: .public)")
                message = String(appLocalized: "Satın alma alındı ama Premium henüz açılmadı. Biraz sonra \"Satın alımları geri yükle\"yi dene.")
            }
            return delivered
        case .unverified:
            logUnverified(verification)
            message = String(appLocalized: "Satın alma doğrulanamadı, bu yüzden Premium açılmadı. Ücret alındıysa \"Satın alımları geri yükle\"yi dene.")
            return false
        }
    }

    private func isPremiumPlan(_ transaction: Transaction) -> Bool {
        guard PremiumConfig.productIDs.contains(transaction.productID) else { return false }
        guard transaction.revocationDate == nil, !transaction.isUpgraded else { return false }
        return true
    }

    private func logUnverified(_ verification: VerificationResult<Transaction>) {
        if case let .unverified(transaction, error) = verification {
            logger.error("Unverified transaction for \(transaction.productID, privacy: .public): \(error.localizedDescription, privacy: .private)")
        }
    }

    /// Turkish, user-facing text for a thrown purchase error; `nil` when the user simply cancelled.
    private func purchaseErrorMessage(_ error: Error) -> String? {
        if error is PurchaseLink.Failure {
            return String(appLocalized: "Hesap bağlantısı doğrulanamadı. Satın alma başlatılmadı.")
        }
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
                return String(appLocalized: "Bu plan şu anda kullanılamıyor. Tekrar dene ile App Store fiyatlarını yenileyebilirsin.")
            default:
                break
            }
        }
        return String(appLocalized: "Satın alma tamamlanamadı. Lütfen biraz sonra tekrar dene.")
    }
}
