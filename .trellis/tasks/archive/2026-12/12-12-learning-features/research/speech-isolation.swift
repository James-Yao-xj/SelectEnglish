// Type-check only. Do not instantiate an engine, query voices or play audio.
import Foundation
import AVFoundation

final class SpeechRelayProbe: NSObject, AVSpeechSynthesizerDelegate {
    let completed: @MainActor @Sendable (ObjectIdentifier) -> Void
    init(completed: @escaping @MainActor @Sendable (ObjectIdentifier) -> Void) { self.completed = completed }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let identifier = ObjectIdentifier(utterance)
        DispatchQueue.main.async { [completed] in completed(identifier) }
    }
}

final class SpeechOwnerProbe {
    var value = 0
    func makeRelay() -> SpeechRelayProbe {
        SpeechRelayProbe { [weak self] _ in self?.value += 1 }
    }
}
