import Foundation

/// Gemini model names, remotely switchable so a retired model never bricks the app
/// (AI_SPEC §17). Remote Config keys: `ai_vision_model`, `ai_chef_model`,
/// `ai_fallback_chef_model`. The Remote Config plumbing lives in `RemoteFlags`;
/// `AIModelConfig` stays as its name for the AI layer (`GeminiAIService(config:)`).
typealias AIModelConfig = RemoteFlags

extension RemoteFlags {
    static let visionModelKey = RemoteFlagKey.aiVisionModel.rawValue
    static let chefModelKey = RemoteFlagKey.aiChefModel.rawValue
    static let fallbackChefModelKey = RemoteFlagKey.aiFallbackChefModel.rawValue
    /// Stable, no-billing Gemini Developer API models (firebase.google.com/docs/ai-logic/models,
    /// checked 2026-12). Vision uses the full Flash model (reads package labels well and answers
    /// within the timeout); TestFlight showed the larger model timing out on pantry photos.
    static let defaultVisionModel = "gemini-3.5-flash"
    static let defaultChefModel = "gemini-3.5-flash-lite"
    /// Tried when the chef model fails (retired, overloaded, quota).
    static let defaultFallbackChefModel = "gemini-3.5-flash"
    private static let maxModelNameLength = 80

    var visionModel: String { modelName(for: .aiVisionModel, fallback: Self.defaultVisionModel) }
    var chefModel: String { modelName(for: .aiChefModel, fallback: Self.defaultChefModel) }
    var fallbackChefModel: String {
        modelName(for: .aiFallbackChefModel, fallback: Self.defaultFallbackChefModel)
    }

    /// Vision models to try in order: the configured model, then the chef models as backups
    /// (deduplicated). Every Flash model reads images.
    var visionModelCandidates: [String] {
        var names: [String] = []
        for name in [visionModel, fallbackChefModel, chefModel] where !names.contains(name) {
            names.append(name)
        }
        return Array(names.prefix(Self.maxVisionAttempts))
    }

    /// At most this many vision models per request, so a stuck photo fails in about a minute.
    static let maxVisionAttempts = 2

    /// Chef models to try in order: the configured model, then the fallback (deduplicated).
    var chefModelCandidates: [String] {
        let primary = chefModel
        let fallback = fallbackChefModel
        return fallback == primary ? [primary] : [primary, fallback]
    }

    private func modelName(for key: RemoteFlagKey, fallback: String) -> String {
        let value = string(key)
        return Self.isPlausibleModelName(value) ? value : fallback
    }

    /// Guards against empty or garbage values typed into the console.
    static func isPlausibleModelName(_ name: String) -> Bool {
        guard !name.isEmpty, name.count <= maxModelNameLength,
              name.hasPrefix("gemini-") || name.hasPrefix("gemma-") else { return false }
        return name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "." || $0 == "_") }
    }
}
