import Foundation

/// Hands-free cooking (roadmap #71): the spoken word that moves cooking mode. Only the most
/// recent words count, so an older "ileri" in the transcript is never acted on twice.
public enum CookingVoiceCommand: Equatable, Sendable {
    case next
    case previous
    case repeatStep

    static let nextWords: Set<String> = ["ileri", "sonraki", "sonrakine", "devam", "geç"]
    static let previousWords: Set<String> = ["geri", "önceki", "öncekine"]
    static let repeatWords: Set<String> = ["tekrar", "tekrarla", "yeniden"]

    /// The command in the last `window` words of `transcript`, latest word winning; nil if none.
    public static func latest(in transcript: String, window: Int = 3) -> CookingVoiceCommand? {
        let words = TextNormalizer.strippingPunctuation(TextNormalizer.normalize(transcript))
            .split(separator: " ")
            .map(String.init)
        for word in words.suffix(max(1, window)).reversed() {
            if nextWords.contains(word) { return .next }
            if previousWords.contains(word) { return .previous }
            if repeatWords.contains(word) { return .repeatStep }
        }
        return nil
    }
}
