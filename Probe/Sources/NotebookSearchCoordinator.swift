import Foundation
import os

/// Share cancellation between the main-thread owner and one search worker.
final class NotebookSearchRequest: Sendable {
    private let cancelled = OSAllocatedUnfairLock(initialState: false)
    func cancel() { cancelled.withLock { $0 = true } }
    var isValid: Bool { cancelled.withLock { !$0 } }
}

/// Run filtering and display ordering serially. Own this lifecycle on the main thread.
/// Completion runs on main for the latest request only; cancellation has no callback.
final class NotebookSearchCoordinator {
    typealias Evaluator = ([SavedAnalysis], String, NotebookSearchRequest) -> [SavedAnalysis]
    private let worker: DispatchQueue
    private let evaluate: Evaluator
    /// Main-thread identity rejects results already queued for publication.
    private var current: NotebookSearchRequest?

    /// Tests can supply a serial worker and gated evaluator. The worker must be serial.
    init(worker: DispatchQueue = DispatchQueue(label: "com.selectenglish.notebook-search", qos: .utility),
         evaluate: @escaping Evaluator = { entries, query, request in
             NotebookSearch.results(in: entries, query: query, shouldContinue: { request.isValid })
         }) {
        self.worker = worker
        self.evaluate = evaluate
    }

    func search(in entries: [SavedAnalysis], query: String, completion: @escaping ([SavedAnalysis]) -> Void) {
        search(in: entries, query: query, order: .savedOrder, completion: completion)
    }

    func search(in entries: [SavedAnalysis], query: String, order: NotebookSearch.Order,
                completion: @escaping ([SavedAnalysis]) -> Void) {
        cancel()
        let request = NotebookSearchRequest()
        current = request
        let evaluate = self.evaluate
        worker.async { [weak self] in
            guard request.isValid else { return }
            let results = evaluate(entries, query, request)
            guard request.isValid else { return }
            let ordered = NotebookSearch.ordered(results, by: order) { request.isValid }
            guard request.isValid else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.current === request, request.isValid else { return }
                self.current = nil
                completion(ordered)
            }
        }
    }

    func cancel() {
        current?.cancel()
        current = nil
    }

    deinit { current?.cancel() }
}
