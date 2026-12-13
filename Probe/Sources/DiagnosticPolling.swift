import Foundation

/// Main-run-loop ownership shared by the help and diagnostic windows.
final class DiagnosticPolling {
    private(set) var timer: Timer?

    func update(helpVisible: Bool, diagnosticsVisible: Bool, tick: @escaping @Sendable (Timer) -> Void) {
        guard helpVisible || diagnosticsVisible else { stop(); return }
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true, block: tick)
        timer?.tolerance = 0.1
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    deinit { stop() }
}
