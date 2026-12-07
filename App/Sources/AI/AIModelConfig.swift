import FirebaseRemoteConfig
import Foundation
import os

/// Gemini model names, remotely switchable so a retired model never bricks the app
/// (AI_SPEC §17). Remote Config keys: `ai_vision_model`, `ai_chef_model`.
@MainActor
final class AIModelConfig {
    static let visionModelKey = "ai_vision_model"
    static let chefModelKey = "ai_chef_model"
    /// Stable, no-billing Gemini Developer API models (firebase.google.com/docs/ai-logic/models,
    /// checked 2026-12). Vision needs the stronger model to read package labels.
    static let defaultVisionModel = "gemini-3.8-flash"
    static let defaultChefModel = "gemini-3.5-flash-lite"
    static let minimumFetchInterval: TimeInterval = 3600
    private static let maxModelNameLength = 80

    nonisolated private static let logger = Logger(subsystem: "com.neyesem.app", category: "AIModelConfig")

    private let remoteConfig: RemoteConfig?
    private var hasStarted = false

    /// - Parameter useRemoteConfig: pass `true` only after `FirebaseApp.configure()`.
    ///   With `false` (UI tests, builds without Firebase) the in-code defaults are used.
    init(useRemoteConfig: Bool) {
        guard useRemoteConfig else {
            remoteConfig = nil
            return
        }
        let config = RemoteConfig.remoteConfig()
        let settings = RemoteConfigSettings()
        settings.minimumFetchInterval = Self.minimumFetchInterval
        config.configSettings = settings
        config.setDefaults([
            Self.visionModelKey: Self.defaultVisionModel as NSString,
            Self.chefModelKey: Self.defaultChefModel as NSString
        ])
        remoteConfig = config
    }

    var visionModel: String { modelName(for: Self.visionModelKey, fallback: Self.defaultVisionModel) }
    var chefModel: String { modelName(for: Self.chefModelKey, fallback: Self.defaultChefModel) }

    /// Fetches and activates remote values in the background. Never blocks startup; on
    /// failure the last activated values (or the defaults) stay in use.
    func start() {
        guard let remoteConfig, !hasStarted else { return }
        hasStarted = true
        remoteConfig.fetchAndActivate { status, error in
            if let error {
                Self.logger.error("Remote Config fetch failed: \(error.localizedDescription, privacy: .public)")
                return
            }
            Self.logger.info("Remote Config activated (status \(status.rawValue, privacy: .public))")
        }
    }

    private func modelName(for key: String, fallback: String) -> String {
        guard let remoteConfig else { return fallback }
        let value = remoteConfig.configValue(forKey: key).stringValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Self.isPlausibleModelName(value) ? value : fallback
    }

    /// Guards against empty or garbage values typed into the console.
    static func isPlausibleModelName(_ name: String) -> Bool {
        guard !name.isEmpty, name.count <= maxModelNameLength,
              name.hasPrefix("gemini-") || name.hasPrefix("gemma-") else { return false }
        return name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "." || $0 == "_") }
    }
}
