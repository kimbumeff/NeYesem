import FirebaseRemoteConfig
import Foundation
import NeYesemCore
import Observation
import os

/// Every Remote Config key the app reads. Names are what you type in the Firebase console.
enum RemoteFlagKey: String, CaseIterable, Sendable {
    case aiVisionModel = "ai_vision_model"
    case aiChefModel = "ai_chef_model"
    case aiFallbackChefModel = "ai_fallback_chef_model"
    case freeChefPerMonth = "free_chef_per_month"
    case freeScanPerMonth = "free_scan_per_month"
    case paywallVariant = "paywall_variant"
    case featureMealPlanner = "feature_meal_planner"
    case featureChefChat = "feature_chef_chat"
    case featureBarcode = "feature_barcode"
    case featureReceiptMode = "feature_receipt_mode"
    case whatsNewVersion = "whats_new_version"
    case curatedCollectionsJSON = "curated_collections_json"
    /// Emergency cost brake: AI requests per device per day; 0 = no cap.
    case aiDailyCap = "ai_daily_cap"
}

/// Paywall layout under test. Unknown remote values fall back to `.a`.
enum PaywallVariant: String, CaseIterable, Sendable {
    case a
    case b
}

/// Remote Config feature flags with in-code defaults, so the app behaves the same offline,
/// in UI tests (`-uiTesting`) and in builds without `GoogleService-Info.plist`.
///
/// Read flags from SwiftUI with `@Environment(RemoteFlags.self) private var flags` and e.g.
/// `if flags.isMealPlannerEnabled { ... }`. Views re-render once fresh values are activated.
/// `AIModelConfig` (used by `GeminiAIService`) is a typealias of this class.
@MainActor
@Observable
final class RemoteFlags {
    static let minimumFetchInterval: TimeInterval = 3600
    /// Free-tier quotas from the console are clamped to this range so a typo cannot
    /// give away (or block) everything.
    static let freeQuotaRange = 0...50

    nonisolated static let logger = Logger(subsystem: "com.neyesem.app", category: "RemoteFlags")

    @ObservationIgnored private let remoteConfig: RemoteConfig?
    @ObservationIgnored private var hasStarted = false
    /// Bumped on every successful activation; every getter reads it so SwiftUI re-renders.
    private(set) var activationCount = 0

    /// - Parameter useRemoteConfig: pass `true` only after `FirebaseApp.configure()`.
    ///   With `false` (UI tests, previews, builds without Firebase) the in-code defaults are used.
    init(useRemoteConfig: Bool) {
        guard useRemoteConfig else {
            remoteConfig = nil
            return
        }
        let config = RemoteConfig.remoteConfig()
        let settings = RemoteConfigSettings()
        settings.minimumFetchInterval = Self.minimumFetchInterval
        config.configSettings = settings
        config.setDefaults(Self.inCodeDefaults)
        remoteConfig = config
    }

    /// Flags backed only by the in-code defaults (previews, UI tests).
    static func defaultsOnly() -> RemoteFlags {
        RemoteFlags(useRemoteConfig: false)
    }

    /// Fetches and activates remote values in the background. Never blocks startup; on
    /// failure the last activated values (or the defaults) stay in use.
    func start() {
        guard let remoteConfig, !hasStarted else { return }
        hasStarted = true
        // Strong capture is fine: the flags live as long as the app.
        remoteConfig.fetchAndActivate { status, error in
            if let error {
                Self.logger.error("Remote Config fetch failed: \(error.localizedDescription, privacy: .public)")
                return
            }
            Self.logger.info("Remote Config activated (status \(status.rawValue, privacy: .public))")
            Task { @MainActor in self.activationCount += 1 }
        }
    }

    // MARK: Feature flags

    var isMealPlannerEnabled: Bool { bool(.featureMealPlanner) }
    var isChefChatEnabled: Bool { bool(.featureChefChat) }
    var isBarcodeEnabled: Bool { bool(.featureBarcode) }
    var isReceiptModeEnabled: Bool { bool(.featureReceiptMode) }
    /// Optional remote override for the curated recipe collections (JSON; empty = bundled).
    var curatedCollectionsJSON: String { string(.curatedCollectionsJSON) }

    var paywallVariant: PaywallVariant {
        PaywallVariant(rawValue: string(.paywallVariant).lowercased()) ?? .a
    }

    /// Version whose "What's new" sheet should be shown; empty = none configured.
    var whatsNewVersion: String { string(.whatsNewVersion) }

    // MARK: Quotas

    var freeChefPerMonth: Int { quota(.freeChefPerMonth, fallback: Self.defaultFreeChefPerMonth) }
    var freeScanPerMonth: Int { quota(.freeScanPerMonth, fallback: Self.defaultFreeScanPerMonth) }

    /// AI requests allowed per device per day; 0 (the default) = no cap. Clamped to 0...500.
    var aiDailyCap: Int {
        _ = activationCount
        guard let remoteConfig else { return 0 }
        let raw = remoteConfig.configValue(forKey: RemoteFlagKey.aiDailyCap.rawValue).stringValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return 0 }
        guard let value = Int(raw) else {
            // A typo in the console ("1,000", "100.0") must not silently switch the cost brake off.
            Self.logger.error("ai_daily_cap is not a whole number (\(raw, privacy: .public)); no cap applied")
            return 0
        }
        if value > 500 { Self.logger.notice("ai_daily_cap \(value, privacy: .public) clamped to 500") }
        return min(max(value, 0), 500)
    }

    /// `UsageLimits.standard` with the free-tier numbers from Remote Config. Premium fair-use
    /// caps stay in code.
    var usageLimits: UsageLimits {
        let standard = UsageLimits.standard
        // Every feature keeps its standard limit (a missing entry would fail closed at 0);
        // only the two remotely tunable free quotas are overridden.
        var free = Dictionary(uniqueKeysWithValues: AIFeature.allCases.map { ($0, standard.limit(for: $0, tier: .free)) })
        free[.chef] = freeChefPerMonth
        free[.photoScan] = freeScanPerMonth
        let premium = Dictionary(uniqueKeysWithValues: AIFeature.allCases.map { ($0, standard.limit(for: $0, tier: .premium)) })
        return UsageLimits(free: free, premium: premium)
    }

    // MARK: Defaults

    static let defaultFreeChefPerMonth = UsageLimits.standard.limit(for: .chef, tier: .free)
    static let defaultFreeScanPerMonth = UsageLimits.standard.limit(for: .photoScan, tier: .free)

    /// The value used when Remote Config is off, unreachable, or has no value for `key`.
    static func defaultValue(for key: RemoteFlagKey) -> NSObject {
        switch key {
        case .aiVisionModel: return AIModelConfig.defaultVisionModel as NSString
        case .aiChefModel: return AIModelConfig.defaultChefModel as NSString
        case .aiFallbackChefModel: return AIModelConfig.defaultFallbackChefModel as NSString
        case .freeChefPerMonth: return NSNumber(value: defaultFreeChefPerMonth)
        case .freeScanPerMonth: return NSNumber(value: defaultFreeScanPerMonth)
        case .paywallVariant: return PaywallVariant.a.rawValue as NSString
        case .featureMealPlanner, .featureChefChat, .featureBarcode, .featureReceiptMode:
            return NSNumber(value: true)
        case .whatsNewVersion, .curatedCollectionsJSON: return "" as NSString
        case .aiDailyCap: return NSNumber(value: 0)
        }
    }

    static var inCodeDefaults: [String: NSObject] {
        Dictionary(uniqueKeysWithValues: RemoteFlagKey.allCases.map { ($0.rawValue, defaultValue(for: $0)) })
    }

    // MARK: Typed readers

    func string(_ key: RemoteFlagKey) -> String {
        _ = activationCount
        guard let remoteConfig else { return (Self.defaultValue(for: key) as? String) ?? "" }
        return remoteConfig.configValue(forKey: key.rawValue).stringValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func bool(_ key: RemoteFlagKey) -> Bool {
        _ = activationCount
        guard let remoteConfig else { return (Self.defaultValue(for: key) as? NSNumber)?.boolValue ?? false }
        return remoteConfig.configValue(forKey: key.rawValue).boolValue
    }

    private func quota(_ key: RemoteFlagKey, fallback: Int) -> Int {
        _ = activationCount
        guard let remoteConfig else { return fallback }
        let raw = remoteConfig.configValue(forKey: key.rawValue).stringValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Int(raw) else { return fallback }
        return min(max(value, Self.freeQuotaRange.lowerBound), Self.freeQuotaRange.upperBound)
    }
}
