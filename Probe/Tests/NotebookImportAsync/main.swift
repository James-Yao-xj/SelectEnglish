import Foundation
import CoreFoundation
import os

func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() { fputs("TEST FAILED: \(message)\n", stderr); exit(1) }
}

@main struct AsyncImportChecks {
    static let old = SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 1), source: "old",
        analysis: Analysis(translation: "旧译文", expressions: []))
    static let latest = SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 2), source: "cafe\u{301}",
        analysis: Analysis(translation: "新译文", expressions: []))
    static let protected = URL(fileURLWithPath: "/synthetic-only/protected")

    static func main() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { check(false, "async import checks timed out") }
        DispatchQueue.main.async { queued() }
        CFRunLoopRun()
        check(false, "main run loop ended unexpectedly")
    }

    static func queued() {
        let queue = DispatchQueue(label: "test.import.queued", qos: .utility)
        let started = DispatchSemaphore(value: 0), release = DispatchSemaphore(value: 0)
        queue.async { started.signal(); check(release.wait(timeout: .now() + 3) == .success, "release queue gate") }
        check(started.wait(timeout: .now() + 3) == .success, "queue gate entered")
        let reads = OSAllocatedUnfairLock(initialState: [String]())
        let flow = NotebookImportCoordinator(worker: queue) { file, directory, _ in
            check(!Thread.isMainThread && directory == protected, "read runs off main with protected directory snapshot")
            reads.withLock { $0.append(file.lastPathComponent) }
            return [old, latest]
        }
        check(!flow.isBusy && reads.withLock { $0.isEmpty }, "constructor has no IO or busy state")
        let obsolete = flow.begin()
        flow.prepare(obsolete, file: URL(fileURLWithPath: "/synthetic-only/obsolete"), protectedDirectory: protected, existing: []) { _ in check(false, "obsolete callback") }
        let current = flow.begin()
        flow.finish(obsolete)
        check(flow.isCurrent(current) && !obsolete.isValid && flow.phase == .choosing, "stale finish cannot clear newer flow")
        var snapshot = [old]
        flow.prepare(current, file: URL(fileURLWithPath: "/synthetic-only/latest"), protectedDirectory: protected, existing: snapshot) { result in
            check(Thread.isMainThread && flow.phase == .ready && flow.isBusy, "main preview retains request ownership until explicit finish")
            switch result {
            case .success(let plan):
                check(plan.additions.map(\.id) == [latest.id] && plan.duplicateCount == 1
                    && Data(plan.additions[0].source.utf8) == Data(latest.source.utf8), "frozen complete-store snapshot yields exact addition/duplicate counts and bytes")
            case .failure: check(false, "latest preparation failed")
            }
            check(reads.withLock { $0 } == ["latest"], "obsolete queued reads skipped and repeated prepare ignored")
            flow.finish(current)
            check(!flow.isBusy && !current.isValid, "explicit cancel/finish invalidates preview token")
            inFlight()
        }
        snapshot.removeAll()
        flow.prepare(current, file: URL(fileURLWithPath: "/synthetic-only/duplicate-call"), protectedDirectory: protected, existing: []) { _ in check(false, "duplicate prepare callback") }
        release.signal()
    }

    static func inFlight() {
        let queue = DispatchQueue(label: "test.import.inflight", qos: .utility)
        let started = DispatchSemaphore(value: 0), release = DispatchSemaphore(value: 0)
        let stopped = OSAllocatedUnfairLock(initialState: false)
        let flow = NotebookImportCoordinator(worker: queue) { file, _, checkpoint in
            try checkpoint()
            if file.lastPathComponent == "replacement" {
                check(stopped.withLock { $0 }, "old worker observed cancellation before replacement")
                return [latest]
            }
            started.signal()
            check(release.wait(timeout: .now() + 3) == .success, "release in-flight reader")
            do { try checkpoint(); check(false, "cancelled reader did not stop") }
            catch is CancellationError { stopped.withLock { $0 = true }; throw CancellationError() }
            return []
        }
        let request = flow.begin()
        flow.prepare(request, file: URL(fileURLWithPath: "/synthetic-only/blocked"), protectedDirectory: protected, existing: []) { _ in check(false, "closed flow cannot preview or commit") }
        check(started.wait(timeout: .now() + 3) == .success, "in-flight reader starts")
        flow.cancel()
        check(!flow.isBusy && !request.isValid, "window-close cancellation invalidates in-flight read")
        let next = flow.begin()
        flow.prepare(next, file: URL(fileURLWithPath: "/synthetic-only/replacement"), protectedDirectory: protected, existing: []) { result in
            guard case .success(let plan) = result else { check(false, "replacement failed"); return }
            check(flow.isCurrent(next) && plan.additions.map(\.id) == [latest.id], "replacement alone publishes")
            flow.finish(next)
            lateMain()
        }
        release.signal()
    }

    static func lateMain() {
        let queue = DispatchQueue(label: "test.import.late-main", qos: .utility)
        let finished = DispatchSemaphore(value: 0)
        let flow = NotebookImportCoordinator(worker: queue) { _, _, _ in [latest] }
        let request = flow.begin()
        flow.prepare(request, file: URL(fileURLWithPath: "/synthetic-only/late"), protectedDirectory: protected, existing: []) { _ in check(false, "main-queued result cannot revive closed flow") }
        queue.async { finished.signal() }
        check(finished.wait(timeout: .now() + 3) == .success, "result queued before close")
        flow.cancel()
        DispatchQueue.main.async { flow.cancel(); errors() }
    }

    static func errors() {
        let flow = NotebookImportCoordinator { _, _, _ in throw NSError(domain: "private-source-and-path", code: 1) }
        let request = flow.begin()
        flow.prepare(request, file: URL(fileURLWithPath: "/synthetic-only/error"), protectedDirectory: protected, existing: []) { result in
            guard case .failure(let failure) = result else { check(false, "reader failure must remain failure"); return }
            check(failure == .invalidFormat && !failure.localizedDescription.contains("private-source"), "unknown errors map to fixed guidance")
            flow.finish(request)
            let known = NotebookImportCoordinator { _, _, _ in throw NotebookImport.Failure.protectedLocation }
            let next = known.begin()
            known.prepare(next, file: URL(fileURLWithPath: "/synthetic-only/known"), protectedDirectory: protected, existing: []) { result in
                guard case .failure(.protectedLocation) = result else { check(false, "typed failure preserved"); return }
                known.finish(next)
                print("Notebook async import checks passed (fake readers; no files/panels/commits)")
                exit(0)
            }
        }
    }
}
