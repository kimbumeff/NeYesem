import Foundation
import NeYesemCore
import Observation

/// Failures the UI can react to. Raw provider errors never reach the user (AI_SPEC §19).
enum AIServiceError: Error, Equatable {
    /// Firebase/AI is not set up in this build (no GoogleService-Info.plist).
    case notConfigured
    /// The user must sign in first (AI calls are tied to an account for rate limiting).
    case signInRequired
    /// Free allowance used up; show the paywall.
    case quotaExceeded(AIFeature)
    /// The model answered, but nothing usable came out (e.g. blurry photo, no food visible).
    case nothingFound
    /// The generated recipe contains one of the user's allergens; it was discarded.
    case unsafeRecipe([Allergen])
    /// Network, timeout, provider or parsing failure.
    case unavailable

    /// Turkish, user-facing text.
    var message: String {
        switch self {
        case .notConfigured:
            return String(localized: "AI özellikleri bu sürümde kapalı.")
        case .signInRequired:
            return String(localized: "AI özelliklerini kullanmak için Profil'den Apple ile giriş yap.")
        case .quotaExceeded:
            return String(localized: "Bu ayki ücretsiz kullanım hakkın doldu.")
        case .nothingFound:
            return String(localized: "Fotoğrafları tam okuyamadık. Daha aydınlık veya daha yakın bir fotoğraf deneyebilirsin.")
        case let .unsafeRecipe(allergens):
            let names: String = allergens.map(\.displayName.localizedKey).sorted().joined(separator: ", ")
            return String(localized: "Oluşan tarif alerjen listendekileri (\(names)) içeriyordu, bu yüzden göstermedik. Tekrar dene.")
        case .unavailable:
            return String(localized: "Şu anda AI'a ulaşamıyoruz. Lütfen biraz sonra tekrar dene.")
        }
    }
}

/// Provider-facing AI calls. Implementations: `GeminiAIService` (Firebase AI Logic) and
/// `MockAIService` (UI tests, previews, builds without Firebase).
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
    func canUse(_ feature: AIFeature) -> Bool
    func recordUse(_ feature: AIFeature)
    /// Remaining free uses this period, or `nil` when unlimited (premium).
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
    private let isSignedIn: () -> Bool

    init(service: any AIService, gate: any AIUsageGate, isSignedIn: @escaping () -> Bool) {
        self.service = service
        self.gate = gate
        self.isSignedIn = isSignedIn
    }

    var isAvailable: Bool { service.isAvailable }

    func remainingUses(_ feature: AIFeature) -> Int? { gate.remainingUses(feature) }

    func scan(images: [Data]) async throws(AIServiceError) -> [ScannedItem] {
        try await checkAccess(.photoScan)
        let items: [ScannedItem]
        do {
            items = try await service.scan(images: images)
        } catch let error as AIServiceError {
            throw error
        } catch {
            throw .unavailable
        }
        gate.recordUse(.photoScan)
        guard !items.isEmpty else { throw .nothingFound }
        return items
    }

    /// Allergy safety is never left to the model: the recipe is checked here before display.
    func chefRecipe(for request: ChefRequest) async throws(AIServiceError) -> Recipe {
        try await checkAccess(.chef)
        let recipe: Recipe
        do {
            recipe = try await service.chefRecipe(for: request)
        } catch let error as AIServiceError {
            throw error
        } catch {
            throw .unavailable
        }
        gate.recordUse(.chef)
        let conflicts = AllergyGuard.allergens(in: recipe).intersection(request.allergies)
        guard conflicts.isEmpty else { throw .unsafeRecipe(Array(conflicts)) }
        return recipe
    }

    func checkAccess(_ feature: AIFeature) async throws(AIServiceError) {
        guard service.isAvailable else { throw .notConfigured }
        guard isSignedIn() else { throw .signInRequired }
        guard gate.canUse(feature) else { throw .quotaExceeded(feature) }
        guard await gate.reserve(feature) else { throw .quotaExceeded(feature) }
    }
}

extension AIServiceError {
    /// Stable snake_case code for analytics events (`ai_chef_failed`, `scan_failed`).
    var analyticsCode: String {
        switch self {
        case .notConfigured: return "not_configured"
        case .signInRequired: return "sign_in_required"
        case .quotaExceeded: return "quota_exceeded"
        case .nothingFound: return "nothing_found"
        case .unsafeRecipe: return "unsafe_recipe"
        case .unavailable: return "unavailable"
        }
    }
}
