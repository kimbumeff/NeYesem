import AVFoundation
import Foundation

/// Reads cooking steps aloud in Turkish (roadmap #70), so the cook can keep their hands in the
/// dough. Mixes with other audio and ducks it; stops when cooking mode closes.
@MainActor
final class StepSpeaker {
    private let synthesizer = AVSpeechSynthesizer()
    private static let language = "tr-TR"

    /// Speaks `text`, cutting off whatever was being read.
    func speak(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        stop()
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers, .mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = AVSpeechSynthesisVoice(language: Self.language)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.95
        synthesizer.speak(utterance)
    }

    func stop() {
        guard synthesizer.isSpeaking else { return }
        synthesizer.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
