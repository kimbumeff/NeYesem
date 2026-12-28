// Retain the existing Firebase Remote Config defaults for compatibility.
typealias AIModelConfig = RemoteFlags

extension RemoteFlags {
    static let defaultVisionModel = "gemini-3.8-flash"
    static let defaultChefModel = "gemini-3.5-flash-lite"
    static let defaultFallbackChefModel = "gemini-3.8-flash"
}
