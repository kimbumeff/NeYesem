// AppAnalytics — product analytics for "Ne Yesem?" (Firebase Analytics, no IDFA, no tracking).
//
// How to log an event:
//   1. In a view:  @Environment(AppAnalytics.self) private var analytics
//   2. Call:       analytics.log(.recipeOpened(id: recipe.id, source: "home"))
//   Previews:      .environment(AppAnalytics.preview)   (no-op, nothing is sent)
//
// Adding an event: add a case to `AnalyticsEvent`, give it a snake_case `name` (≤ 40 chars,
// no `firebase_`/`google_`/`ga_` prefix) and its `parameters`. Never put PII or free text in
// parameters: no names, emails, notes, ingredient text — only ids, counts, enums and short codes.
// String values are sanitized to [a-z0-9._-] and capped at 100 characters anyway.
//
// Nothing is sent when the user turned analytics off (AppSettings.analyticsEnabled), in UI tests
// (`-uiTesting`), in previews, or in builds without GoogleService-Info.plist.

import FirebaseAnalytics
import Foundation
import Observation

/// Every product event the app logs. Parameter names are snake_case and ≤ 40 characters.
enum AnalyticsEvent: Equatable, Sendable {
    case onboardingCompleted
    case pantryItemAdded(count: Int, source: String)
    case pantryBatchAdded(count: Int)
    case recipeOpened(id: String, source: String)
    case cookingStarted(id: String)
    case cookingFinished(id: String)
    case recipeCooked(id: String)
    case shoppingItemAdded(source: String)
    case shoppingMovedToPantry(count: Int)
    case aiChefRequested
    case aiChefSucceeded
    case aiChefFailed(code: String)
    case scanStarted
    case scanSucceeded(count: Int)
    case scanFailed(code: String)
    case paywallShown(source: String)
    /// `variant`: the paywall layout under test (A/B), so conversion can be compared per variant.
    case purchaseStarted(product: String, variant: String)
    case purchaseSucceeded(product: String, variant: String)
    case shareRecipe(id: String)
    case widgetOpened
    case signup(method: String)

    enum Param {
        static let count = "count"
        static let source = "source"
        static let recipeID = "recipe_id"
        static let code = "code"
        static let productID = "product_id"
        static let method = "method"
        static let variant = "variant"
    }

    var name: String {
        switch self {
        case .onboardingCompleted: return "onboarding_completed"
        case .pantryItemAdded: return "pantry_item_added"
        case .pantryBatchAdded: return "pantry_batch_added"
        case .recipeOpened: return "recipe_opened"
        case .cookingStarted: return "cooking_started"
        case .cookingFinished: return "cooking_finished"
        case .recipeCooked: return "recipe_cooked"
        case .shoppingItemAdded: return "shopping_item_added"
        case .shoppingMovedToPantry: return "shopping_moved_to_pantry"
        case .aiChefRequested: return "ai_chef_requested"
        case .aiChefSucceeded: return "ai_chef_succeeded"
        case .aiChefFailed: return "ai_chef_failed"
        case .scanStarted: return "scan_started"
        case .scanSucceeded: return "scan_succeeded"
        case .scanFailed: return "scan_failed"
        case .paywallShown: return "paywall_shown"
        case .purchaseStarted: return "purchase_started"
        case .purchaseSucceeded: return "purchase_succeeded"
        case .shareRecipe: return "share_recipe"
        case .widgetOpened: return "widget_opened"
        // Google Analytics' recommended sign-up event, so it shows up in standard reports.
        case .signup: return "sign_up"
        }
    }

    /// Only ids, counts and short codes. `nil` when the event has no parameters.
    var parameters: [String: Any]? {
        switch self {
        case let .pantryItemAdded(count, source):
            return [Param.count: count, Param.source: Self.clean(source)]
        case let .pantryBatchAdded(count), let .shoppingMovedToPantry(count), let .scanSucceeded(count):
            return [Param.count: count]
        case let .recipeOpened(id, source):
            return [Param.recipeID: Self.clean(id), Param.source: Self.clean(source)]
        case let .cookingStarted(id), let .cookingFinished(id), let .recipeCooked(id), let .shareRecipe(id):
            return [Param.recipeID: Self.clean(id)]
        case let .shoppingItemAdded(source), let .paywallShown(source):
            return [Param.source: Self.clean(source)]
        case let .aiChefFailed(code), let .scanFailed(code):
            return [Param.code: Self.clean(code)]
        case let .purchaseStarted(product, variant), let .purchaseSucceeded(product, variant):
            return [Param.productID: Self.clean(product), Param.variant: Self.clean(variant)]
        case let .signup(method):
            return [Param.method: Self.clean(method)]
        case .onboardingCompleted, .aiChefRequested, .aiChefSucceeded, .scanStarted, .widgetOpened:
            return nil
        }
    }

    /// Analytics string parameter values are limited to 100 characters.
    static let maxValueLength = 100

    /// Lowercased `[a-z0-9._-]` only, so free text (names, notes) can't slip through.
    static func clean(_ value: String) -> String {
        let allowed = value.lowercased().filter { character in
            character.isASCII && (character.isLetter || character.isNumber || character == "_" || character == "." || character == "-")
        }
        let trimmed = String(allowed.prefix(maxValueLength))
        return trimmed.isEmpty ? "unknown" : trimmed
    }
}

/// Facade injected into the SwiftUI environment by `NeYesemApp`.
@MainActor
@Observable
final class AppAnalytics {
    @ObservationIgnored private let isLive: Bool
    @ObservationIgnored private var isEnabled: Bool
    @ObservationIgnored private let crashReporter: CrashReporter

    /// - Parameters:
    ///   - isLive: `true` only when `FirebaseApp.configure()` ran (never in UI tests/previews).
    ///   - isEnabled: the user's consent (`AppSettings.analyticsEnabled`).
    init(isLive: Bool, isEnabled: Bool, crashReporter: CrashReporter = .shared) {
        self.isLive = isLive
        self.isEnabled = isEnabled
        self.crashReporter = crashReporter
        applyConsent(isEnabled)
    }

    /// No-op instance for previews and UI tests.
    static let preview = AppAnalytics(isLive: false, isEnabled: false)

    func log(_ event: AnalyticsEvent) {
        guard isLive, isEnabled else { return }
        Analytics.logEvent(event.name, parameters: event.parameters)
        crashReporter.breadcrumb(event: event.name)
    }

    /// Applies the user's choice immediately (Analytics supports this at runtime) and
    /// persists it inside the SDK for the next launch. Ads-related consent is always denied.
    func setCollectionEnabled(_ enabled: Bool) {
        isEnabled = enabled
        applyConsent(enabled)
    }

    private func applyConsent(_ enabled: Bool) {
        guard isLive else { return }
        Analytics.setConsent([
            .analyticsStorage: enabled ? .granted : .denied,
            .adStorage: .denied,
            .adUserData: .denied,
            .adPersonalization: .denied
        ])
        Analytics.setAnalyticsCollectionEnabled(enabled)
    }
}
