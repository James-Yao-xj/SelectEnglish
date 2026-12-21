import AppKit
import Carbon

/// Keep explicit browser preferences separate from per-app exclusions.
struct CopyFallbackPolicy: Sendable {
    var browsersEnabled: Bool = true
    var excludedIDs: Set<String> = []

    static func needsCopy(translation: Bool, text: String, secureField: Bool) -> Bool {
        translation && text.isEmpty && !secureField
    }

    func allows(_ id: String) -> Bool {
        guard !id.isEmpty else { return false }
        return BrowserCopySource.supportedBrowsers.contains(id) ? browsersEnabled : !excludedIDs.contains(id)
    }
}

/// Bind each action to the approved process captured at the trigger.
struct BrowserCopySource: Sendable {
    let pid: pid_t
    let launchDate: Date?
    let bundleID: String
    let policy: CopyFallbackPolicy
    var window: CapturedSelectionWindow? = nil
    static let supportedBrowsers: Set<String> = ["com.google.Chrome", "com.apple.Safari", "org.chromium.Chromium", "com.microsoft.edgemac", "com.brave.Browser", "org.mozilla.firefox"]
    func matches(pid: pid_t?, launchDate: Date?, bundleID: String?) -> Bool {
        policy.allows(self.bundleID) && self.pid == pid && self.launchDate == launchDate && self.bundleID == bundleID
    }
    func validateWindow(permit: SelectionCapturePermit) async throws {
        guard await window?.isCurrentAsync(permit: permit) != false else { throw CancellationError() }
    }
    var isForegroundProcess: Bool {
        guard !IsSecureEventInputEnabled(), let app = NSWorkspace.shared.frontmostApplication, !app.isTerminated else { return false }
        return matches(pid: app.processIdentifier, launchDate: app.launchDate, bundleID: app.bundleIdentifier)
    }
}

/// Describe the only key events that this feature may create.
struct BrowserCopyKeyIntent: Equatable {
    let keyCode: CGKeyCode
    let keyDown: Bool
    let command: Bool
}

protocol BrowserCopyEventPoster {
    associatedtype Event
    func make(_ intent: BrowserCopyKeyIntent) -> Event?
    func post(_ event: Event, to pid: pid_t)
}

/// Send one Command-C pair to a fixed process, with mandatory key-up cleanup.
struct BrowserCopyShortcut<Poster: BrowserCopyEventPoster> {
    let poster: Poster
    let isCurrent: () -> Bool
    func perform(to pid: pid_t) throws {
        guard isCurrent() else { throw CancellationError() }
        guard let down = poster.make(BrowserCopyKeyIntent(keyCode: 8, keyDown: true, command: true)),
              let up = poster.make(BrowserCopyKeyIntent(keyCode: 8, keyDown: false, command: true)) else {
            throw AppError.message("无法创建复制快捷键事件。")
        }
        guard isCurrent() else { throw CancellationError() }
        poster.post(down, to: pid)
        // No cancellation branch may skip release of the original process after key-down.
        poster.post(up, to: pid)
        // The caller observes clipboard changeCount before it performs cancellation cleanup.
    }
}

private struct NativeBrowserCopyEventPoster: BrowserCopyEventPoster {
    func make(_ intent: BrowserCopyKeyIntent) -> CGEvent? {
        guard let event = CGEvent(keyboardEventSource: nil, virtualKey: intent.keyCode, keyDown: intent.keyDown) else { return nil }
        event.flags = intent.command ? .maskCommand : []
        return event
    }
    func post(_ event: CGEvent, to pid: pid_t) {
        // Never use a system-wide event tap or activate a different application.
        event.postToPid(pid)
    }
}

/// Prepare a process-specific shortcut before the clipboard transaction starts.
// Immutable handle; posting stays on one shared serial queue.
final class BrowserCopyFallback: @unchecked Sendable {
    private static let queue = DispatchQueue(label: "com.selectenglish.browser-copy")
    private let source: BrowserCopySource
    private let permit: SelectionCapturePermit
    private init(source: BrowserCopySource, permit: SelectionCapturePermit) { self.source = source; self.permit = permit }

    @MainActor static func prepare(source: BrowserCopySource, permit: SelectionCapturePermit) async throws -> BrowserCopyFallback {
        let releaseDeadline = ProcessInfo.processInfo.systemUptime + 0.6
        while NSEvent.pressedMouseButtons & 1 != 0 {
            guard permit.isValid, source.isForegroundProcess else { throw CancellationError() }
            guard ProcessInfo.processInfo.systemUptime < releaseDeadline else { throw AppError.message("请松开触控板后重新重按。") }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        try Task.checkCancellation()
        guard permit.isValid, source.isForegroundProcess else { throw CancellationError() }
        return BrowserCopyFallback(source: source, permit: permit)
    }

    func performCopy() async throws {
        try Task.checkCancellation()
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            Self.queue.async {
                do {
                    let shortcut = BrowserCopyShortcut(poster: NativeBrowserCopyEventPoster(), isCurrent: {
                        self.permit.isValid && self.source.isForegroundProcess && self.source.window?.isCurrentOnWorker != false
                            && self.permit.isValid && self.source.isForegroundProcess
                    })
                    try shortcut.perform(to: self.source.pid)
                    continuation.resume()
                } catch { continuation.resume(throwing: error) }
            }
        }
        // Do not throw after posting: the clipboard transaction must observe the copied version first.
    }
}
