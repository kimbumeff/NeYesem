import CryptoKit
import Foundation
import NeYesemCore
import Observation

/// Failures the UI can react to. Raw provider errors never reach the user (AI_SPEC §19).
enum AIServiceError: Error, Equatable {
    /// Firebase/AI is not set up in this build (no GoogleService-Info.plist).
    case notConfigured
    /// The user must sign in first (AI calls are tied to an account for rate limiting).
    case signInRequired
    case sharingPermissionRequired
    case adultVerificationRequired
    /// Confirmed monthly limit. Only free users may be offered an upgrade.
    case quotaExceeded(AIFeature)
    /// The model answered, but nothing usable came out (e.g. blurry photo, no food visible).
    case nothingFound
    /// The generated recipe contains one of the user's allergens; it was discarded.
    case unsafeRecipe([Allergen])
    /// Network, timeout, provider or parsing failure.
    case foodSafety
    case unavailable
    /// The remote daily cost brake (`ai_daily_cap`) is reached on this device.
    case dailyLimitReached

    /// Turkish, user-facing text.
    var message: String {
        switch self {
        case .notConfigured:
            return String(appLocalized: "AI özellikleri bu sürümde kapalı.")
        case .signInRequired:
            return String(appLocalized: "AI özellikleri için Profil’den giriş yap.")
        case .adultVerificationRequired:
            return String(appLocalized: "Bulut AI için 18 yaşını doldurduğunun doğrulanması gerekir. Tarifleri ve dolabını AI olmadan kullanabilirsin.")
        case .sharingPermissionRequired:
            return String(appLocalized: "Profil → Gizlilik bölümünde OpenAI ile paylaşıma izin verip tekrar dene.")
        case .quotaExceeded:
            return String(appLocalized: "Bu özellik için aylık hakkın doldu.")
        case .dailyLimitReached:
            return String(appLocalized: "Bugünlük AI kullanımı doldu. Yarın yeniden deneyebilirsin.")
        case .nothingFound:
            return String(appLocalized: "Fotoğrafları tam okuyamadık. Daha aydınlık veya daha yakın bir fotoğraf deneyebilirsin.")
        case let .unsafeRecipe(allergens):
            let names: String = allergens.map(\.displayName.localizedKey).sorted().joined(separator: ", ")
            return String(appLocalized: "Oluşan tarif alerjen listendekileri (\(names)) içeriyordu, bu yüzden göstermedik. Tekrar dene.")
        case .foodSafety: return String(appLocalized: "Bu yanıtı gıda güvenliği açısından doğrulayamadık. Başka bir yemek sorabilirsin.")
        case .unavailable:
            return String(appLocalized: "Şu anda AI'a ulaşamıyoruz. Lütfen biraz sonra tekrar dene.")
        }
    }
}

/// The cloud adapter, offline fallback and UI mock implement this protocol.
@MainActor
protocol AIService: AnyObject {
    var isAvailable: Bool { get }
    /// `images` are JPEG data, already downscaled by the caller (max 1600 px, quality ~0.7).
    func scan(images: [Data]) async throws -> [ScannedItem]
    func chefRecipe(for request: ChefRequest) async throws -> Recipe
}

/// Decides whether an AI feature may be used now and records usage.
/// Implemented by the subscription feature (`UsageTracker`).
@MainActor
protocol AIUsageGate: AnyObject {
    var hasPremium: Bool { get }
    func canUse(_ feature: AIFeature) -> Bool
    func recordUse(_ feature: AIFeature)
    /// Remaining free uses this period, or `nil` when Premium hides the remaining balance.
    func remainingUses(_ feature: AIFeature) -> Int?
    /// Reserves the use on the server for signed-in users; false = monthly limit reached.
    func reserve(_ feature: AIFeature) async -> Bool
}

/// What the UI talks to: applies the usage gate and the deterministic allergy check,
/// then calls the provider. Views get it from the environment.
@MainActor
@Observable
final class AIClient {
    let service: any AIService
    let gate: any AIUsageGate
    private let currentUID: () -> String?
    static let consentKey = "com.neyesem.openaiConsent.v1"
    private var approvedUID: String?
    private(set) var consentRevision = UUID()
    var historyOwner: String? { currentUID() }

    func canComplete(_ revision: UUID) -> Bool {
        hasPremium && !Task.isCancelled && revision == consentRevision && sharingAllowed
    }

    func confirmAccess(_ revision: UUID) throws(AIServiceError) {
        guard canComplete(revision) else { throw .sharingPermissionRequired }
    }

    var sharingAllowed: Bool {
        get { approvedUID != nil && approvedUID == currentUID() }
        set {
            expiration?.cancel()
            lastVision = nil
            consentRevision = UUID()
            defaults.set(consentRevision.uuidString, forKey: Self.consentKey + ".revision")
            approvedUID = newValue ? currentUID() : nil
            defaults.set(approvedUID, forKey: Self.consentKey)
        }
    }
    /// Remote emergency cap on AI requests per device per day (0 = none).
    @ObservationIgnored private let dailyCap: () -> Int
    @ObservationIgnored private let defaults: UserDefaults
    private static let budgetKey = "com.neyesem.ai.dailyBudget.v1"

    init(
        service: any AIService,
        gate: any AIUsageGate,
        currentUID: @escaping () -> String?,
        dailyCap: @escaping () -> Int = { 0 },
        defaults: UserDefaults = .standard
    ) {
        self.service = service
        self.gate = gate
        self.currentUID = currentUID
        self.approvedUID = defaults.string(forKey: Self.consentKey)
        self.dailyCap = dailyCap
        self.defaults = defaults
    }

    private var budget: DailyAIBudget {
        get {
            guard let data = defaults.data(forKey: Self.budgetKey),
                  let value = try? JSONDecoder().decode(DailyAIBudget.self, from: data) else { return DailyAIBudget() }
            return value
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) { defaults.set(data, forKey: Self.budgetKey) }
        }
    }

    var hasPremium: Bool { gate.hasPremium }
    var isAvailable: Bool { service.isAvailable && hasPremium }

    func remainingUses(_ feature: AIFeature) -> Int? { gate.remainingUses(feature) }

    func shouldOfferPremium(for error: AIServiceError) -> Bool {
        guard case let .quotaExceeded(feature) = error else { return false }
        return gate.remainingUses(feature) != nil
    }

    enum VisionAnswer {
        case items([ScannedItem])
        case dish(DishAnalysis)
    }

    struct VisionKey: Equatable {
        let owner: String
        let language: String
        let feature: AIFeature
        let digests: [Data]
    }

    @ObservationIgnored private var lastVision: (key: VisionKey, answer: VisionAnswer, until: ContinuousClock.Instant)?
    @ObservationIgnored private var expiration: Task<Void, Never>?

    func visionKey(_ feature: AIFeature, _ images: [Data]) -> VisionKey? {
        guard !Task.isCancelled, sharingAllowed, isAvailable, let owner = currentUID(),
              !images.isEmpty, images.count <= ImageCompressor.maxImages else { return nil }
        return VisionKey(owner: owner, language: ContentLocale.current.rawValue, feature: feature,
                         digests: images.map { Data(SHA256.hash(data: $0)) })
    }

    func previousVision(_ key: VisionKey?) -> VisionAnswer? {
        guard let key, let lastVision, lastVision.key == key, lastVision.until > .now else { return nil }
        return lastVision.answer
    }

    func rememberVision(_ answer: VisionAnswer, key: VisionKey?) {
        guard let key, key.owner == currentUID(), sharingAllowed else { return }
        expiration?.cancel()
        lastVision = (key, answer, .now.advanced(by: .seconds(300)))
        expiration = Task { [weak self] in
            try? await Task.sleep(for: .seconds(300))
            if !Task.isCancelled { self?.lastVision = nil }
        }
    }

    func scan(images: [Data]) async throws(AIServiceError) -> [ScannedItem] {
        let key = visionKey(.photoScan, images)
        if case let .items(items)? = previousVision(key) { return items }
        let access = try await checkAccess(.photoScan)
        let items: [ScannedItem]
        do {
            items = try await service.scan(images: images)
        } catch let error as AIServiceError {
            throw error
        } catch {
            throw .unavailable
        }
        try confirmAccess(access)
        guard !items.isEmpty else { throw .nothingFound }
        rememberVision(.items(items), key: key)
        gate.recordUse(.photoScan)
        return items
    }

    /// Allergy safety is never left to the model: the recipe is checked here before display.
    func chefRecipe(for request: ChefRequest) async throws(AIServiceError) -> Recipe {
        let access = try await checkAccess(.chef)
        let recipe: Recipe
        do {
            recipe = try await service.chefRecipe(for: request)
        } catch let error as AIServiceError {
            throw error
        } catch {
            throw .unavailable
        }
        try confirmAccess(access)
        let conflicts = AllergyGuard.allergens(in: recipe).intersection(request.allergies)
        guard conflicts.isEmpty else { throw .unsafeRecipe(Array(conflicts)) }
        let instructions = ([recipe.title, recipe.summary] + recipe.steps.map(\.instruction)).joined(separator: " ")
        guard !FoodReplyGuard.requiresReview(instructions) else { throw .foodSafety }
        gate.recordUse(.chef)
        return recipe
    }

    func checkAccess(_ feature: AIFeature) async throws(AIServiceError) -> UUID {
        guard hasPremium else { throw .quotaExceeded(feature) }
        let revision = consentRevision
        guard service.isAvailable else { throw .notConfigured }
        guard let uid = currentUID() else { throw .signInRequired }
        guard sharingAllowed else { throw .sharingPermissionRequired }
        let date = Date()
        guard budget.allows(cap: dailyCap(), at: date, calendar: .current) else { throw .dailyLimitReached }
        guard gate.canUse(feature) else { throw .quotaExceeded(feature) }
        guard await gate.reserve(feature) else { throw .quotaExceeded(feature) }
        guard hasPremium, currentUID() == uid, sharingAllowed, revision == consentRevision else { throw .sharingPermissionRequired }
        guard !Task.isCancelled else { throw .unavailable }
        budget = budget.recording(at: date, calendar: .current)
        return revision
    }
}

extension AIServiceError {
    /// Stable snake_case code for analytics events (`ai_chef_failed`, `scan_failed`).
    var analyticsCode: String {
        switch self {
        case .notConfigured: return "not_configured"
        case .adultVerificationRequired: return "adult_verification_required"
        case .sharingPermissionRequired: return "sharing_permission_required"
        case .signInRequired: return "sign_in_required"
        case .quotaExceeded: return "quota_exceeded"
        case .nothingFound: return "nothing_found"
        case .unsafeRecipe: return "unsafe_recipe"
        case .foodSafety: return "food_safety"
        case .unavailable: return "unavailable"
        case .dailyLimitReached: return "daily_limit"
        }
    }
}
