import Foundation
import AVFoundation
import os

func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() { fputs("TEST FAILED: \(message)\n", stderr); exit(1) }
}

/// Record only synthetic requests. No native speech objects or voices are used.
final class FakeSpeechEngine: SpeechEngine {
    struct Request { let text: String; let rate: SpeechRate; let id: UUID; let completion: (UUID) -> Void }
    var requests: [Request] = []
    var stops = 0
    var failure: Error?
    var finishImmediately = false
    var finishOnStop = false

    func speak(_ text: String, rate: SpeechRate, requestID: UUID, completion: @escaping (UUID) -> Void) throws {
        if let failure { throw failure }
        requests.append(Request(text: text, rate: rate, id: requestID, completion: completion))
        if finishImmediately { completion(requestID) }
    }
    func stop() {
        stops += 1
        if finishOnStop, let last = requests.last { last.completion(last.id) }
    }
    func complete(_ index: Int) { let request = requests[index]; request.completion(request.id) }
}

/// Observe lifetime without keeping the fake policy owner alive.
final class WeakPlaybackOwner {
    weak var value: SpeechPlayback?
    init(_ value: SpeechPlayback?) { self.value = value }
}

@main struct SpeechChecks {
    static func main() {
        let engine = FakeSpeechEngine()
        var factories = 0
        let playback = SpeechPlayback(makeEngine: { factories += 1; return engine })
        var changes = 0
        playback.onChange = { check(Thread.isMainThread, "policy observer remains on main"); changes += 1 }
        check(playback.rate == .normal, "normal rate is the unchanged default")
        check(SpeechRate.normal.systemValue == AVSpeechUtteranceDefaultSpeechRate
            && SpeechRate.slow.systemValue < SpeechRate.normal.systemValue
            && SpeechRate.slow.systemValue >= AVSpeechUtteranceMinimumSpeechRate
            && SpeechRate.slow.systemValue <= AVSpeechUtteranceMaximumSpeechRate,
            "pure SDK numeric rate mapping is bounded without creating speech objects")
        playback.setRate(.slow)
        playback.setRate(.normal)
        playback.stop()
        check(factories == 0 && engine.stops == 0 && playback.state == .idle, "construct/stop-before-play has zero engine effects")
        for text in ["", " \n\u{2003}", String(repeating: "\u{2003}", count: 20_001)] {
            playback.play(text)
            check(playback.state == .problem(.empty) && !SpeechPlayback.canPlay(text), "blank selected text rejects locally")
        }
        for unit in ["x", "测", "😀", "e\u{301}", "\r\n", "👩‍💻"] {
            let boundary = SelectedTextLimit.maximumUTF16Units / unit.utf16.count
            for count in (boundary - 1)...(boundary + 1) {
                for suffix in ["", "x", "😀"] {
                    let value = String(repeating: unit, count: count) + suffix
                    let expected = value.utf16.count <= SelectedTextLimit.maximumUTF16Units
                        && !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    check(SpeechPlayback.canPlay(value) == expected, "button eligibility uses the raw UTF16 boundary")
                }
            }
        }
        let over = String(repeating: "e\u{301}", count: 10_001)
        playback.play(over)
        check(playback.state == .problem(.tooLong) && !SpeechPlayback.canPlay(over)
            && factories == 0 && engine.requests.isEmpty, "UTF16-overbound combining text cannot start or create engine")
        let raw = "  cafe\u{301} 😀\n<speak><audio src='https://example.invalid'>literal</audio></speak>  "
        playback.play(raw)
        check(factories == 1 && playback.isSpeaking && Array(engine.requests[0].text.utf8) == Array(raw.utf8), "explicit play passes exact NFD/emoji/whitespace/markup-looking bytes to fake engine")
        check(engine.requests[0].rate == .normal, "normal enum reaches first explicit fake request")
        let old = engine.requests[0]
        engine.finishOnStop = true
        playback.play("Next selected original")
        check(engine.stops == 1 && factories == 1 && playback.isSpeaking, "replacement stops old request and reuses engine without synchronous-stop state corruption")
        let next = engine.requests[1]
        old.completion(old.id)
        check(playback.isSpeaking, "late old completion cannot finish replacement")
        next.completion(UUID())
        check(playback.isSpeaking, "unknown request token cannot change playback")
        playback.stop()
        check(playback.state == .idle && playback.status.isEmpty && engine.stops == 2, "explicit stop clears state before synchronous engine completion")
        next.completion(next.id)
        check(playback.state == .idle, "completion after stop cannot revive state")

        let exact = String(repeating: "😀", count: 10_000)
        playback.play(exact)
        check(SpeechPlayback.canPlay(exact) && engine.requests.last!.text.utf16.count == 20_000, "exact UTF16 selection boundary plays without truncation")
        engine.complete(2)
        check(playback.state == .idle, "current completion clears only current request")
        engine.finishImmediately = true
        playback.play("Synchronous completion")
        check(playback.state == .idle, "synchronous finish cannot leave a false speaking state")
        engine.finishImmediately = false
        engine.failure = SpeechEngineError.voiceUnavailable
        playback.play("Missing voice")
        check(playback.state == .problem(.voiceUnavailable) && playback.status.contains("Alex"), "missing installed voice gives actionable fixed guidance")
        engine.failure = NSError(domain: "synthetic-speech", code: 1, userInfo: [NSLocalizedDescriptionKey: "private-source-and-path"])
        playback.play("Generic failure")
        check(playback.state == .problem(.failed) && !playback.status.contains("private-source-and-path"), "raw engine failure details are not displayed")
        engine.failure = nil
        playback.play("Retry after voice installation")
        check(playback.isSpeaking && factories == 1, "explicit retry can recover without restarting policy")
        playback.stop()
        check(changes > 0, "state transitions notify the UI without engine polling")

        playback.play("Normal request before changing rate")
        let normalRequest = engine.requests.last!
        let requestCount = engine.requests.count, stopsBeforeRate = engine.stops
        playback.setRate(.slow)
        check(playback.rate == .slow && playback.state == .idle && engine.stops == stopsBeforeRate + 1
            && engine.requests.count == requestCount && factories == 1, "rate change stops active request without new speech or factory")
        let rateChanges = changes
        playback.setRate(.slow)
        check(changes == rateChanges && engine.stops == stopsBeforeRate + 1, "unchanged rate is a no-op")
        let slowRaw = "  cafe\u{301} slow \n<speak>literal</speak>  "
        playback.play(slowRaw)
        check(engine.requests.last!.rate == .slow && Data(engine.requests.last!.text.utf8) == Data(slowRaw.utf8),
            "next explicit play captures slow rate with unchanged raw bytes")
        normalRequest.completion(normalRequest.id)
        check(playback.isSpeaking && playback.rate == .slow, "old rate completion cannot end current slow request")
        playback.setRate(.normal)
        engine.requests.last!.completion(engine.requests.last!.id)
        check(playback.state == .idle && playback.rate == .normal && engine.requests.count == requestCount + 1,
            "rate change invalidates late slow completion and never auto replays")

        // A pending engine completion must not retain a released playback owner.
        let releaseEngine = FakeSpeechEngine()
        releaseEngine.finishOnStop = true
        var releaseFactories = 0
        var released: SpeechPlayback? = SpeechPlayback(makeEngine: { releaseFactories += 1; return releaseEngine })
        let releasedOwner = WeakPlaybackOwner(released)
        released?.play("Synthetic playback owner release")
        let releasedRequest = releaseEngine.requests[0]
        released = nil
        check(releasedOwner.value == nil && releaseEngine.stops == 1 && releaseFactories == 1,
            "release stops active fake request once despite synchronous completion and does not retain owner")
        releasedRequest.completion(releasedRequest.id)
        check(releasedOwner.value == nil && releaseEngine.requests.count == 1 && releaseEngine.stops == 1 && releaseFactories == 1,
            "retained late fake completion cannot recreate a released owner or effects")
        let unusedEngine = FakeSpeechEngine()
        var unusedFactories = 0
        var unused: SpeechPlayback? = SpeechPlayback(makeEngine: { unusedFactories += 1; return unusedEngine })
        let unusedOwner = WeakPlaybackOwner(unused)
        unused = nil
        check(unusedOwner.value == nil && unusedFactories == 0 && unusedEngine.requests.isEmpty && unusedEngine.stops == 0,
            "release before explicit play has no factory or engine effects")

        // Use fake identities only, never AVSpeechUtterance or a system engine.
        let object = NSObject()
        let identity = ObjectIdentifier(object)
        let registry = SpeechRequestRegistry()
        let first = UUID(), second = UUID()
        registry.register(identity, requestID: first)
        let captured = registry.take(identity)
        check(captured == first && registry.take(identity) == nil, "terminal token is consumed only once")
        registry.register(identity, requestID: second)
        check(captured == first && registry.take(identity) == second, "a captured token cannot turn into a later request using the same identity")
        registry.register(identity, requestID: second)
        registry.clear()
        check(registry.take(identity) == nil, "stop invalidates native callback mappings")
        registry.register(identity, requestID: first)
        let taken = OSAllocatedUnfairLock(initialState: [UUID]())
        let group = DispatchGroup()
        for _ in 0..<2 {
            group.enter()
            DispatchQueue.global(qos: .utility).async {
                if let id = registry.take(identity) { taken.withLock { $0.append(id) } }
                group.leave()
            }
        }
        check(group.wait(timeout: .now() + 2) == .success && taken.withLock { $0 } == [first], "racing terminal callbacks consume one token")
        print("Speech checks passed (fake engine only; no voice query or audio)")
    }
}
