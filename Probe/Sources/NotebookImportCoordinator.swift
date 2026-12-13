import Foundation
import os

/// Shared cancellation only; native flow ownership and phases stay on main.
final class NotebookImportRequest: Sendable {
    private let cancelled = OSAllocatedUnfairLock(initialState: false)
    func checkCancellation() throws {
        if !isValid { throw CancellationError() }
    }
    func cancel() { cancelled.withLock { $0 = true } }
    var isValid: Bool { cancelled.withLock { !$0 } }
}

/// Main-thread file-choice/prepare/preview lifetime. This owner never commits or presents UI.
final class NotebookImportCoordinator {
    enum Phase { case choosing, preparing, ready }
    typealias Reader = (URL, URL, () throws -> Void) throws -> [SavedAnalysis]
    private let worker: DispatchQueue
    private let read: Reader
    private var current: NotebookImportRequest?
    private(set) var phase: Phase?
    var isBusy: Bool { current != nil }

    init(worker: DispatchQueue = DispatchQueue(label: "com.selectenglish.notebook-import", qos: .utility),
         read: @escaping Reader = { try NotebookImport.read(from: $0, protectedDirectory: $1, checkCancellation: $2) }) {
        self.worker = worker
        self.read = read
    }

    func begin() -> NotebookImportRequest {
        cancel()
        let request = NotebookImportRequest()
        current = request
        phase = .choosing
        return request
    }

    func isCurrent(_ request: NotebookImportRequest) -> Bool { current === request && request.isValid }

    /// Capture the complete existing collection, not filtered visible results.
    /// Cancellation skips queued reads/discards completion, but need not interrupt active file IO.
    func prepare(_ request: NotebookImportRequest, file: URL, protectedDirectory: URL, existing: [SavedAnalysis],
                 completion: @escaping (Result<NotebookImport.Plan, NotebookImport.Failure>) -> Void) {
        guard isCurrent(request), phase == .choosing else { return }
        phase = .preparing
        let read = self.read
        worker.async { [weak self] in
            guard request.isValid else { return }
            let result: Result<NotebookImport.Plan, NotebookImport.Failure>
            do {
                let incoming = try read(file, protectedDirectory, request.checkCancellation)
                guard request.isValid else { return }
                result = .success(try NotebookImport.plan(incoming: incoming, existing: existing,
                                                          checkCancellation: request.checkCancellation))
            } catch { result = .failure((error as? NotebookImport.Failure) ?? .invalidFormat) }
            guard request.isValid else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.isCurrent(request), self.phase == .preparing else { return }
                self.phase = .ready
                completion(result)
            }
        }
    }

    func finish(_ request: NotebookImportRequest) {
        guard isCurrent(request) else { return }
        cancel()
    }

    func cancel() {
        current?.cancel()
        current = nil
        phase = nil
    }

    deinit { current?.cancel() }
}
