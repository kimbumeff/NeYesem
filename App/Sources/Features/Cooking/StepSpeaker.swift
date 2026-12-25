import AVFoundation
import Foundation
import os

/// Reads cooking steps aloud in Turkish (roadmap #70), so the cook can keep their hands in the
/// dough. Ducks other audio. `onFinish` fires when the *current* reading ends or is cut off, so
/// cooking mode can resume listening for voice commands without hearing its own voice. A reading
/// replaced by a newer one does not fire it (its late `didCancel` would end `isReading` early).
@MainActor
final class StepSpeaker: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private static let language = "tr-TR"
    private static let log = Logger(subsystem: "com.neyesem.app", category: "StepSpeaker")
    private var current: AVSpeechUtterance?

    var onFinish: (() -> Void)?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// Speaks `text`, cutting off whatever was being read.
    func speak(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            current = nil
            onFinish?()
            return
        }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .duckOthers, .mixWithOthers])
            try session.setActive(true)
        } catch {
            Self.log.error("Audio session for read-aloud failed: \(error.localizedDescription, privacy: .private)")
        }
        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = AVSpeechSynthesisVoice(language: Self.language)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.95
        // Set before stopping, so the old utterance's cancel callback is recognised as stale.
        current = utterance
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        synthesizer.speak(utterance)
    }

    /// Stops reading and releases the audio session (cooking mode closed or read-aloud off).
    func stop() {
        current = nil
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            Self.log.error("Releasing the audio session failed: \(error.localizedDescription, privacy: .private)")
        }
        onFinish?()
    }

    private func finished(_ id: ObjectIdentifier) {
        guard let current, ObjectIdentifier(current) == id else { return }
        self.current = nil
        onFinish?()
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.finished(id) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.finished(id) }
    }
}
