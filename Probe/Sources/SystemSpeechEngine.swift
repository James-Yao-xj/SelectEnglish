import Foundation
import AVFoundation

extension SpeechRate {
    /// SDK parameter selection only; perceived timing still depends on the system voice.
    var systemValue: Float {
        let requested = AVSpeechUtteranceDefaultSpeechRate * (self == .slow ? 0.75 : 1)
        return min(AVSpeechUtteranceMaximumSpeechRate, max(AVSpeechUtteranceMinimumSpeechRate, requested))
    }
}

/// The SDK can call this relay from another thread. Only tokens cross to main.
private final class SystemSpeechDelegate: NSObject, AVSpeechSynthesizerDelegate {
    private let requests: SpeechRequestRegistry
    private let completed: @MainActor @Sendable (UUID) -> Void

    init(requests: SpeechRequestRegistry, completed: @escaping @MainActor @Sendable (UUID) -> Void) {
        self.requests = requests
        self.completed = completed
    }

    private func ended(_ utterance: AVSpeechUtterance) {
        // Resolve while the native object is alive, before its address can be reused.
        guard let id = requests.take(ObjectIdentifier(utterance)) else { return }
        DispatchQueue.main.async { [completed] in completed(id) }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) { ended(utterance) }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) { ended(utterance) }
}

/// Main-thread adapter. Query Alex and create the synthesizer only on explicit speak.
final class SystemSpeechEngine: SpeechEngine {
    private let requests = SpeechRequestRegistry()
    private var synthesizer: AVSpeechSynthesizer?
    private var active: (id: UUID, completion: (UUID) -> Void)?
    private lazy var relay = SystemSpeechDelegate(requests: requests) { [weak self] id in self?.finished(id) }

    func speak(_ text: String, rate: SpeechRate, requestID: UUID, completion: @escaping (UUID) -> Void) throws {
        stop()
        // SDK identifier lookup returns nil if Alex is not installed. Do not fall back.
        guard let voice = AVSpeechSynthesisVoice(identifier: AVSpeechSynthesisVoiceIdentifierAlex) else {
            throw SpeechEngineError.voiceUnavailable
        }
        if synthesizer == nil {
            let synthesizer = AVSpeechSynthesizer()
            synthesizer.delegate = relay
            self.synthesizer = synthesizer
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        utterance.rate = rate.systemValue
        utterance.prefersAssistiveTechnologySettings = false
        active = (requestID, completion)
        requests.register(ObjectIdentifier(utterance), requestID: requestID)
        synthesizer!.speak(utterance)
    }

    func stop() {
        let hadActiveRequest = active != nil
        active = nil
        requests.clear()
        if hadActiveRequest { _ = synthesizer?.stopSpeaking(at: .immediate) }
    }

    private func finished(_ id: UUID) {
        guard let active, active.id == id else { return }
        self.active = nil
        active.completion(id)
    }
}
