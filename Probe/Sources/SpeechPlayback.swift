import Foundation
import os

enum SpeechRate { case normal, slow }

/// Main-thread engine contract. Completion reports an ended request on main.
protocol SpeechEngine: AnyObject {
    func speak(_ text: String, rate: SpeechRate, requestID: UUID, completion: @escaping (UUID) -> Void) throws
    func stop()
}

enum SpeechEngineError: Error, Equatable { case voiceUnavailable }

/// Convert a live native identity to a request token before crossing queues.
final class SpeechRequestRegistry: Sendable {
    private let requests = OSAllocatedUnfairLock(initialState: [ObjectIdentifier: UUID]())
    func register(_ identity: ObjectIdentifier, requestID: UUID) {
        requests.withLock { $0[identity] = requestID }
    }
    func take(_ identity: ObjectIdentifier) -> UUID? {
        requests.withLock { $0.removeValue(forKey: identity) }
    }
    func clear() { requests.withLock { $0.removeAll() } }
}

/// Own explicit selected-text playback on main. Construction never starts an engine.
final class SpeechPlayback {
    enum Problem: Equatable { case empty, tooLong, voiceUnavailable, failed }
    enum State: Equatable { case idle, speaking, problem(Problem) }
    private let makeEngine: () -> SpeechEngine
    private var engine: SpeechEngine?
    private var activeID: UUID?
    private(set) var state: State = .idle
    private(set) var rate: SpeechRate = .normal
    var onChange: (() -> Void)?

    init(makeEngine: @escaping () -> SpeechEngine = { SystemSpeechEngine() }) { self.makeEngine = makeEngine }

    var isSpeaking: Bool { state == .speaking }
    var status: String {
        switch state {
        case .idle: return ""
        case .speaking: return "正在朗读。"
        case .problem(.empty): return "请先显示需要朗读的英文。"
        case .problem(.tooLong): return "文本过长，请缩短后朗读（长度上限 20,000）。"
        case .problem(.voiceUnavailable): return "未找到 Alex 英语音色，请在系统语音设置安装后重试。"
        case .problem(.failed): return "朗读未能开始，请检查系统语音后重试。"
        }
    }

    // Button refresh can reject oversized history before scanning all its whitespace.
    static func canPlay(_ text: String) -> Bool {
        !exceedsLimit(text) && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private static func exceedsLimit(_ text: String) -> Bool {
        let units = text.utf16
        return units.index(units.startIndex, offsetBy: SelectedTextLimit.maximumUTF16Units + 1,
                           limitedBy: units.endIndex) != nil
    }

    private static func inputProblem(_ text: String) -> Problem? {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .empty }
        if exceedsLimit(text) { return .tooLong }
        return nil
    }

    /// Stop an older request, then play the unchanged selected snapshot.
    /// Invalid input never creates an engine or starts a new request.
    func play(_ text: String) {
        stop()
        if let problem = Self.inputProblem(text) {
            state = .problem(problem)
            onChange?()
            return
        }
        let engine = self.engine ?? makeEngine()
        self.engine = engine
        let requestID = UUID()
        activeID = requestID
        state = .speaking
        do {
            try engine.speak(text, rate: rate, requestID: requestID) { [weak self] id in self?.finished(id) }
        } catch {
            guard activeID == requestID else { return }
            activeID = nil
            state = .problem((error as? SpeechEngineError) == .voiceUnavailable ? .voiceUnavailable : .failed)
            engine.stop()
        }
        onChange?()
    }

    /// Changing a preference never starts an engine or restarts speech automatically.
    func setRate(_ value: SpeechRate) {
        guard value != rate else { return }
        stop()
        rate = value
        onChange?()
    }

    /// Invalidate before stopping so synchronous or late end events cannot revive state.
    func stop() {
        let hadActiveRequest = activeID != nil
        guard hadActiveRequest || state != .idle else { return }
        activeID = nil
        state = .idle
        if hadActiveRequest { engine?.stop() }
        onChange?()
    }

    private func finished(_ id: UUID) {
        guard activeID == id else { return }
        activeID = nil
        state = .idle
        onChange?()
    }

    deinit {
        activeID = nil
        engine?.stop()
    }
}
