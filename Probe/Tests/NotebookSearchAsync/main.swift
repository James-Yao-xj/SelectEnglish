import Foundation
import CoreFoundation
import os

func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    guard condition() else {
        fputs("TEST FAILED: \(message)\n", stderr)
        exit(1)
    }
}

@main struct AsyncSearchChecks {
    static let old = SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 0), source: "old source",
        analysis: Analysis(translation: "旧译文", expressions: []))
    static let latest = SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 1), source: "new cafe\u{301} source",
        analysis: Analysis(translation: "新译文", expressions: []))

    static func main() {
        let cancelled = NotebookSearchRequest()
        cancelled.cancel()
        check(NotebookSearch.results(in: [old], query: "", shouldContinue: { cancelled.isValid }).isEmpty, "cancelled blank query cannot return records")
        var blankChecks = 0
        let cancelledBlank = NotebookSearch.results(in: [old], query: " \n", shouldContinue: {
            blankChecks += 1
            return blankChecks == 1
        })
        check(cancelledBlank.isEmpty && blankChecks == 2, "blank branch rechecks cancellation after query normalization")
        var checks = 0
        let partial = NotebookSearch.results(in: [old, latest], query: "source", shouldContinue: {
            checks += 1
            return checks <= 2
        })
        check(partial.isEmpty && checks == 3, "cancellation between records discards partial matches")

        let word = Analysis.Vocabulary(word: "term", partOfSpeech: "noun", meaning: "释义")
        let phrase = Analysis.Expression(phrase: "phrase", meaning: "表达", usage: "usage", example: "example")
        for words in [true, false] {
            let long = SavedAnalysis(id: UUID(), createdAt: latest.createdAt, source: "long",
                analysis: Analysis(translation: "译文",
                    expressions: words ? [] : Array(repeating: phrase, count: 129),
                    vocabulary: words ? Array(repeating: word, count: 129) : []))
            var polls = 0
            let stopped = NotebookSearch.results(in: [old, long], query: "source") {
                polls += 1
                return polls < 5
            }
            check(stopped.isEmpty && polls == 5, "cancel inside one large nested list discards earlier matches")
            var earlyPolls = 0
            let early = NotebookSearch.results(in: [long], query: words ? "term" : "phrase") {
                earlyPolls += 1
                return true
            }
            check(early.map(\.id) == [long.id] && earlyPolls == 3, "first nested hit skips later batches and returns once")
        }

        let mixed = (0..<8192).map { $0.isMultiple(of: 2) ? latest : old }
        var orderChecks = 0
        let sorted = NotebookSearch.ordered(mixed, by: .oldestFirst) {
            orderChecks += 1
            return true
        }
        check(sorted.count == mixed.count && sorted.prefix(4096).allSatisfy { $0.id == old.id }
            && sorted.suffix(4096).allSatisfy { $0.id == latest.id }, "complete sort retains repeated records")
        // Eight key batches, comparison polls, eight output batches, final check.
        check(orderChecks > 17, "large mixed sort checks cancellation within comparisons")
        for stop in [2, 9, orderChecks - 1, orderChecks] {
            var calls = 0
            let discarded = NotebookSearch.ordered(mixed, by: .oldestFirst) {
                calls += 1
                return calls < stop
            }
            check(discarded.isEmpty && calls == stop, "no partial order after cancellation")
        }
        for order in [NotebookSearch.Order.savedOrder, .oldestFirst] {
            check(NotebookSearch.ordered(sorted, by: order) { false }.isEmpty, "ordered shortcuts respect cancellation")
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
            fputs("TEST FAILED: asynchronous search checks timed out\n", stderr)
            exit(1)
        }
        DispatchQueue.main.async { queuedSupersession() }
        // A CF run loop keeps the actual main thread alive without starting an app.
        // dispatchMain can service the main queue after the original thread exits.
        CFRunLoopRun()
        check(false, "main run loop returned before checks completed")
    }

    static func queuedSupersession() {
        let worker = DispatchQueue(label: "test.search.queued", qos: .utility)
        let started = DispatchSemaphore(value: 0)
        let release = DispatchSemaphore(value: 0)
        let calls = OSAllocatedUnfairLock(initialState: [String]())
        let callbacks = OSAllocatedUnfairLock(initialState: [String]())
        let firstRequest = OSAllocatedUnfairLock<NotebookSearchRequest?>(initialState: nil)
        let wrongThread = OSAllocatedUnfairLock(initialState: false)
        let coordinator = NotebookSearchCoordinator(worker: worker) { entries, query, request in
            if Thread.isMainThread { wrongThread.withLock { $0 = true } }
            calls.withLock { $0.append(query) }
            if query == "blocked" {
                firstRequest.withLock { $0 = request }
                started.signal()
                check(release.wait(timeout: .now() + 3) == .success, "release blocked worker")
                return entries // Deliberately ignore cancellation; publication must still reject it.
            }
            return NotebookSearch.results(in: entries, query: query, shouldContinue: { request.isValid })
        }
        coordinator.search(in: [old], query: "blocked") { _ in callbacks.withLock { $0.append("blocked") } }
        check(started.wait(timeout: .now() + 3) == .success, "worker starts without a main callback")
        coordinator.cancel()
        check(firstRequest.withLock { $0?.isValid } == false, "explicit cancellation reaches in-flight request")
        coordinator.search(in: [old], query: "obsolete queued") { _ in callbacks.withLock { $0.append("obsolete queued") } }
        var snapshot = [latest]
        coordinator.search(in: snapshot, query: "CAFÉ") { results in
            check(Thread.isMainThread, "latest completion runs on main")
            callbacks.withLock { $0.append("latest") }
            check(results.map(\.id) == [latest.id] && Array(results[0].source.utf8) == Array(latest.source.utf8), "latest query and immutable record snapshot survive source changes")
            check(calls.withLock { $0 } == ["blocked", "CAFÉ"], "obsolete queued query never evaluates")
            check(callbacks.withLock { $0 } == ["latest"], "cancelled in-flight and queued requests never publish")
            check(!wrongThread.withLock { $0 }, "search evaluation stays off main")
            coordinator.cancel() // Retain the owner through completion and release on main.
            queuedPublication()
        }
        snapshot.removeAll()
        release.signal()
    }

    static func queuedPublication() {
        let worker = DispatchQueue(label: "test.search.publication", qos: .utility)
        let drained = DispatchSemaphore(value: 0)
        let callbacks = OSAllocatedUnfairLock(initialState: [String]())
        let coordinator = NotebookSearchCoordinator(worker: worker) { entries, _, _ in entries }
        coordinator.search(in: [old], query: "old") { _ in callbacks.withLock { $0.append("old") } }
        worker.async { drained.signal() }
        // Keep main occupied until the old completion is already queued behind this block.
        check(drained.wait(timeout: .now() + 3) == .success, "old computation and publication dispatch finish")
        coordinator.cancel()
        coordinator.search(in: [latest], query: "new") { results in
            check(Thread.isMainThread && results.map(\.id) == [latest.id], "replacement result reaches main")
            callbacks.withLock { $0.append("new") }
            check(callbacks.withLock { $0 } == ["new"], "late main-queued result cannot publish after cancellation")
            coordinator.cancel()
            defaultEvaluation()
        }
    }

    static func defaultEvaluation() {
        let coordinator = NotebookSearchCoordinator()
        coordinator.search(in: [old, latest], query: "CAFÉ") { results in
            check(Thread.isMainThread && results.map(\.id) == [latest.id], "default evaluator retains canonical Unicode search behavior")
            coordinator.cancel()
            orderedSupersession()
        }
    }
    static func orderedSupersession() {
        let worker = DispatchQueue(label: "test.search.ordered", qos: .utility)
        let drained = DispatchSemaphore(value: 0)
        let callbacks = OSAllocatedUnfairLock(initialState: [String]())
        let coordinator = NotebookSearchCoordinator(worker: worker)
        coordinator.search(in: [latest, old], query: "", order: .oldestFirst) { _ in callbacks.withLock { $0.append("old order") } }
        worker.async { drained.signal() }
        check(drained.wait(timeout: .now() + 3) == .success, "old order already queued for main")
        var snapshot = [old, latest]
        coordinator.search(in: snapshot, query: "", order: .newestFirst) { results in
            check(Thread.isMainThread && results.map(\.id) == [latest.id, old.id], "blank query still sorts on worker with latest captured order and snapshot")
            callbacks.withLock { $0.append("latest order") }
            check(callbacks.withLock { $0 } == ["latest order"], "same-query order change rejects old main-queued order")
            check(Data(results[0].source.utf8) == Data(latest.source.utf8), "ordered worker preserves raw source")
            coordinator.cancel()
            print("Notebook async search checks passed")
            exit(0)
        }
        snapshot.removeAll()
    }

}
