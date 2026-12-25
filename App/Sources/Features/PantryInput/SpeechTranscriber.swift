import AVFoundation
import Foundation
import Observation
import os
import Speech

private let speechLogger = Logger(subsystem: "com.neyesem.app", category: "Speech")

/// Hold-to-talk Turkish speech recognition (tr-TR, on device when the phone supports it).
/// `start()` on press, `stop()` on release; the finished sentence arrives in `finishedTranscript`
/// and `finishCount` is bumped.
@MainActor
@Observable
final class SpeechTranscriber {
    enum State: Equatable {
        case idle
        case listening
        case finishing
        case denied
        case unavailable
    }

    static let localeIdentifier = "tr-TR"
    /// After release we wait this long for the recognizer's final answer, then use the partial one.
    static let finishTimeoutNanoseconds: UInt64 = 1_500_000_000

    private(set) var state: State = .idle
    /// Live text while listening.
    private(set) var transcript = ""
    private(set) var finishedTranscript = ""
    private(set) var finishCount = 0

    @ObservationIgnored private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: SpeechTranscriber.localeIdentifier))
    @ObservationIgnored private let audioEngine = AVAudioEngine()
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var session = 0

    var isListening: Bool { state == .listening }

    // MARK: Permissions

    /// Asks for speech + microphone permission once (on screen appear). Updates `state`.
    func prepare() async {
        guard let recognizer, recognizer.isAvailable else {
            state = .unavailable
            return
        }
        let speech = await Self.speechAuthorization()
        guard speech == .authorized else {
            state = .denied
            return
        }
        let microphone = await Self.microphonePermission()
        state = microphone ? .idle : .denied
    }

    nonisolated private static func speechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        let current = SFSpeechRecognizer.authorizationStatus()
        guard current == .notDetermined else { return current }
        return await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    nonisolated private static func microphonePermission() async -> Bool {
        switch AVAudioApplication.shared.recordPermission {
        case .granted: return true
        case .denied: return false
        case .undetermined: return await AVAudioApplication.requestRecordPermission()
        @unknown default: return false
        }
    }

    // MARK: Listening

    func start() {
        guard state == .idle else { return }
        guard let recognizer, recognizer.isAvailable else {
            state = .unavailable
            return
        }
        guard SFSpeechRecognizer.authorizationStatus() == .authorized,
              AVAudioApplication.shared.recordPermission == .granted else {
            Task { await prepare() }
            return
        }
        do {
            try begin(with: recognizer)
            state = .listening
        } catch {
            speechLogger.error("Speech start failed: \(String(describing: error), privacy: .private)")
            tearDown()
            state = .unavailable
        }
    }

    func stop() {
        guard state == .listening else { return }
        state = .finishing
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        let current = session
        Task {
            try? await Task.sleep(nanoseconds: Self.finishTimeoutNanoseconds)
            if self.session == current, self.state == .finishing { self.finish() }
        }
    }

    /// Stops without delivering a result (screen closed).
    func cancel() {
        tearDown()
        if state == .listening || state == .finishing { state = .idle }
    }

    private func begin(with recognizer: SFSpeechRecognizer) throws {
        tearDown()
        session += 1
        transcript = ""
        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
        try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        self.request = request
        // A busy or switching microphone (call, Bluetooth hand-off) reports an empty format, and
        // installTap then raises an Objective-C exception Swift cannot catch.
        let inputFormat = audioEngine.inputNode.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw MicrophoneUnavailable()
        }

        let current = session
        let onUpdate: @Sendable (String?, Bool, Bool) -> Void = { [weak self] text, isFinal, failed in
            Task { @MainActor in self?.receive(text: text, isFinal: isFinal, failed: failed, session: current) }
        }
        task = Self.recognitionTask(recognizer: recognizer, request: request, onUpdate: onUpdate)
        Self.installTap(on: audioEngine.inputNode, request: request)
        audioEngine.prepare()
        try audioEngine.start()
    }

    /// Built outside the main actor: these callbacks run on audio / recognizer queues.
    nonisolated private static func installTap(on node: AVAudioInputNode, request: SFSpeechAudioBufferRecognitionRequest) {
        let format = node.outputFormat(forBus: 0)
        node.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
    }

    nonisolated private static func recognitionTask(
        recognizer: SFSpeechRecognizer,
        request: SFSpeechAudioBufferRecognitionRequest,
        onUpdate: @escaping @Sendable (String?, Bool, Bool) -> Void
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            let text = result?.bestTranscription.formattedString
            onUpdate(text, result?.isFinal ?? false, error != nil)
        }
    }

    private func receive(text: String?, isFinal: Bool, failed: Bool, session: Int) {
        guard session == self.session else { return }
        if let text, !text.isEmpty { transcript = text }
        guard isFinal || failed else { return }
        if failed, state == .listening {
            speechLogger.info("Recognition ended with an error while listening")
        }
        if state == .finishing || state == .listening { finish() }
    }

    private func finish() {
        finishedTranscript = transcript
        finishCount += 1
        tearDown()
        state = .idle
    }

    private func tearDown() {
        if audioEngine.isRunning { audioEngine.stop() }
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        request = nil
        task?.cancel()
        task = nil
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            speechLogger.info("Audio session deactivate: \(String(describing: error), privacy: .private)")
        }
    }
}

/// The input node has no usable format right now; `begin` callers treat it like any start failure.
private struct MicrophoneUnavailable: Error {}
