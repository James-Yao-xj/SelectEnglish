import Foundation
import Darwin

func check(_ condition: @autoclosure () -> Bool, _ message: String) throws {
    if !condition() { throw AppError.message("TEST FAILED: " + message) }
}

/// Require a busy error from the real store, not an unrelated file failure.
func expectBusy(_ operation: () throws -> Void) throws {
    do { try operation() }
    catch {
        try check(error.localizedDescription.contains("其他实例"), "store reports lock contention")
        return
    }
    throw AppError.message("TEST FAILED: store mutated while another process held its lock")
}

@main struct NotebookLockChecks {
    static func main() throws {
        if CommandLine.arguments.count == 3 && CommandLine.arguments[1] == "--hold" {
            try hold(in: URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true))
            return
        }
        if CommandLine.arguments.count == 4 && CommandLine.arguments[1] == "--save" {
            try saveFromSnapshot(in: URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true), label: CommandLine.arguments[3])
            return
        }
        try verifyInteractiveFavorites()
        try verifyReloadSnapshots()
        try verifyStore()
        try verifySimultaneousWriters()
    }

    static func verifyInteractiveFavorites() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("favorites.json")
        let store = NotebookStore(file: file)
        let source = "é", result = Analysis(translation: "fixture", expressions: [])
        let inserted = try store.save(source: source, analysis: result)
        let original = store.entries[0], bytes = try Data(contentsOf: file)
        let again = try store.save(source: source, analysis: result)
        let reopened = NotebookStore(file: file)
        let repeated = try reopened.save(source: source, analysis: result)
        let unchanged = try Data(contentsOf: file)
        try check(inserted && !again && !repeated && bytes == unchanged && reopened.entries.map(\.id) == [original.id],
                  "exact repeat retains UUID, date and bytes across reopen")

        let alternative = Analysis(translation: "fixture", expressions: [], sentenceExplanation: "another")
        try reopened.save(source: source, analysis: alternative)
        try reopened.save(source: "e\u{301}", analysis: result)
        let imported = SavedAnalysis(id: UUID(), createdAt: original.createdAt, source: source, analysis: result)
        let plan = try NotebookImport.plan(incoming: [imported], existing: reopened.entries)
        _ = try reopened.applyImport(plan)
        try check(reopened.entries.count == 4, "retain alternate analysis, distinct raw source and imported UUID")

        func expectRejected(_ operation: () throws -> Void) throws {
            do { try operation() } catch { return }
            throw AppError.message("TEST FAILED: stale favorite action accepted")
        }
        let edited = SavedAnalysis(id: original.id, createdAt: original.createdAt, source: source, analysis: alternative)
        try expectRejected { try store.save(source: source, analysis: result) }
        try expectRejected { try store.delete(confirmed: original, selectedID: original.id) }
        try expectRejected { try reopened.delete(confirmed: edited, selectedID: original.id) }
        try expectRejected { try reopened.delete(confirmed: original, selectedID: imported.id) }
        try expectRejected { try reopened.delete(confirmed: original, selectedID: nil) }
        try reopened.delete(confirmed: original, selectedID: original.id)
        try expectRejected { try reopened.delete(confirmed: original, selectedID: original.id) }
        let final = NotebookStore(file: file)
        try check(final.entries.count == 3 && final.entries.last?.id == imported.id,
                  "confirmed deletion removes only the original record after prepend")
        print("PASS: exact favorite saves, import identity and guarded deletion")
    }

    static func verifyReloadSnapshots() throws {
        let manager = FileManager.default
        let root = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try manager.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: root) }
        let file = root.appendingPathComponent("reload.json")
        let store = NotebookStore(file: file)
        store.reload()
        try check(store.entries.isEmpty && store.loadError == nil, "repeated missing snapshot succeeds")
        let id = UUID(), date = Date(timeIntervalSince1970: 123.125)
        let analysis = Analysis(translation: "合成", expressions: [])
        func bytes(_ text: String) throws -> Data {
            try JSONEncoder().encode([SavedAnalysis(id: id, createdAt: date, source: text, analysis: analysis)])
        }
        let first = try bytes("A"), second = try bytes("B")
        try check(first.count == second.count, "equal byte-count fixture")
        let stamp = Date(timeIntervalSince1970: 1_600_000_000)
        for data in [first, first, second] {
            try data.write(to: file, options: .atomic)
            try manager.setAttributes([.modificationDate: stamp], ofItemAtPath: file.path)
            store.reload()
        }
        try check(store.loadError == nil && store.entries.first?.source == "B", "size, date and UUID cannot mask changed content")
        try Data(repeating: 0, count: second.count).write(to: file)
        store.reload()
        try check(store.loadError != nil && store.entries.first?.source == "B", "same-size corruption retains the last readable snapshot")
        try second.write(to: file)
        store.reload()
        try check(store.loadError == nil && store.entries.first?.source == "B"
                  && !manager.fileExists(atPath: file.appendingPathExtension("lock").path), "exact restoration clears failure without sidecar")
        try (second + Data([32])).write(to: file)
        store.reload()
        try store.save(source: "after whitespace-only external edit", analysis: analysis)
        store.reload()
        store.reload()
        try check(store.loadError == nil && store.entries.map(\.id).last == id && store.entries.count == 2,
                  "byte-only change updates write baseline and local commit remains reloadable")
        try manager.removeItem(at: file)
        store.reload()
        try check(store.entries.isEmpty && store.loadError == nil, "removal invalidates a previously validated snapshot")
        print("PASS: byte-exact notebook reload, same-size change, repair and post-write validation")
    }

    /// Start this CLI test worker without opening a native application.
    static func worker(_ arguments: [String]) throws -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        return process
    }

    /// Load before the barrier so both writers use the same persisted snapshot.
    static func saveFromSnapshot(in folder: URL, label: String) throws {
        let store = NotebookStore(file: folder.appendingPathComponent("notebook.json"))
        try check(store.loadError == nil, "writer opens the shared fixture")
        try Data().write(to: folder.appendingPathComponent("ready-" + label))
        let deadline = ProcessInfo.processInfo.systemUptime + 5
        while !FileManager.default.fileExists(atPath: folder.appendingPathComponent("release").path) {
            try check(ProcessInfo.processInfo.systemUptime < deadline, "writer barrier has a bounded lifetime")
            Thread.sleep(forTimeInterval: 0.005)
        }
        let outcome: String
        do {
            try store.save(source: label, analysis: Analysis(translation: "合成测试", expressions: []))
            outcome = "SAVED"
        } catch {
            let message = error.localizedDescription
            try check(message.contains("其他实例") || message.contains("其他程序修改"), "losing writer reports contention or stale snapshot")
            outcome = "REJECTED"
        }
        try Data(outcome.utf8).write(to: folder.appendingPathComponent("result-" + label))
    }

    /// Hold only a synthetic fixture lock. A lost parent cannot leave this worker waiting.
    static func hold(in folder: URL) throws {
        let file = folder.appendingPathComponent("notebook.json.lock")
        let descriptor = open(file.path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        try check(descriptor >= 0, "fixture lock opens")
        defer { close(descriptor) }
        try check(flock(descriptor, LOCK_EX | LOCK_NB) == 0, "fixture lock acquired")
        try Data().write(to: folder.appendingPathComponent("ready"))
        let deadline = ProcessInfo.processInfo.systemUptime + 5
        while !FileManager.default.fileExists(atPath: folder.appendingPathComponent("release").path) {
            try check(ProcessInfo.processInfo.systemUptime < deadline, "fixture holder has a bounded lifetime")
            Thread.sleep(forTimeInterval: 0.005)
        }
    }

    static func verifyStore() throws {
        let manager = FileManager.default
        let folder = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: folder) }
        let file = folder.appendingPathComponent("notebook.json")
        let lock = file.appendingPathExtension("lock")
        let analysis = Analysis(translation: "合成测试", expressions: [])
        let store = NotebookStore(file: file)
        try store.save(source: "Original fixture", analysis: analysis)
        let originalID = store.entries[0].id
        let originalBytes = try Data(contentsOf: file)
        // Reading must not create or acquire write ownership.
        let readOnlyFile = folder.appendingPathComponent("read-only.json")
        try originalBytes.write(to: readOnlyFile)
        let readOnly = NotebookStore(file: readOnlyFile)
        readOnly.reload()
        let afterReadOnly = try Data(contentsOf: readOnlyFile)
        try check(readOnly.loadError == nil && afterReadOnly == originalBytes
                  && !manager.fileExists(atPath: readOnlyFile.appendingPathExtension("lock").path),
                  "open and reload remain read-only and do not create a sidecar")

        // A separate process holds the same stable inode used by production writes.
        let holder = try worker(["--hold", folder.path])
        defer {
            if holder.isRunning { holder.terminate(); holder.waitUntilExit() }
        }
        let deadline = ProcessInfo.processInfo.systemUptime + 5
        while !manager.fileExists(atPath: folder.appendingPathComponent("ready").path) {
            try check(holder.isRunning && ProcessInfo.processInfo.systemUptime < deadline, "fixture holder starts")
            Thread.sleep(forTimeInterval: 0.005)
        }
        store.reload()
        try check(store.loadError == nil && store.entries.map(\.id) == [originalID], "read-only reload does not require write ownership")
        try expectBusy { try store.save(source: "Must not commit", analysis: analysis) }
        try expectBusy { try store.delete(id: originalID) }
        let imported = SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 123), source: "Imported fixture", analysis: analysis)
        let importPlan = try NotebookImport.plan(incoming: [imported], existing: store.entries)
        try expectBusy { _ = try store.applyImport(importPlan) }
        let afterBusy = try Data(contentsOf: file)
        try check(afterBusy == originalBytes && store.entries.map(\.id) == [originalID], "busy writes preserve bytes and memory")
        try Data().write(to: folder.appendingPathComponent("release"))
        while holder.isRunning {
            try check(ProcessInfo.processInfo.systemUptime < deadline, "fixture holder releases")
            Thread.sleep(forTimeInterval: 0.005)
        }
        holder.waitUntilExit()
        try check(holder.terminationStatus == 0, "fixture holder exits cleanly")

        // Closing the holder permits retry; data replacement must not replace the lock inode.
        let lockInode = try manager.attributesOfItem(atPath: lock.path)[.systemFileNumber] as! NSNumber
        let importedCount = try store.applyImport(importPlan)
        try check(importedCount == 1 && NotebookStore(file: file).entries.map(\.id) == [originalID, imported.id], "busy import preview retries safely after another process releases ownership")
        try store.delete(id: imported.id)
        try store.save(source: "Successful retry", analysis: analysis)
        try store.delete(id: originalID)
        let currentInode = try manager.attributesOfItem(atPath: lock.path)[.systemFileNumber] as! NSNumber
        let lockBytes = try Data(contentsOf: lock)
        let reopened = NotebookStore(file: file)
        try check(lockInode == currentInode && lockBytes.isEmpty, "empty sidecar persists across atomic data writes")
        try check(reopened.entries.count == 1 && reopened.entries[0].source == "Successful retry", "retry and deletion persist")

        // Failure to open the lock must not create notebook data or publish a favorite.
        let blockedFile = folder.appendingPathComponent("blocked.json")
        let blockedLock = blockedFile.appendingPathExtension("lock")
        try manager.createDirectory(at: blockedLock, withIntermediateDirectories: false)
        let blocked = NotebookStore(file: blockedFile)
        do {
            try blocked.save(source: "Blocked fixture", analysis: analysis)
            throw AppError.message("accepted invalid lock path")
        } catch { try check(error.localizedDescription != "accepted invalid lock path", "lock open failure propagates") }
        try check(blocked.entries.isEmpty && !manager.fileExists(atPath: blockedFile.path), "lock failure preserves absent data")
        try manager.removeItem(at: blockedLock)
        try blocked.save(source: "Recovered fixture", analysis: analysis)
        try check(NotebookStore(file: blockedFile).entries.count == 1, "lock open failure permits later retry")
        print("PASS: cross-process notebook contention, preservation, release/retry and stable sidecar")
    }

    static func verifySimultaneousWriters() throws {
        let manager = FileManager.default
        for _ in 0..<4 {
            let folder = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
            defer { try? manager.removeItem(at: folder) }
            let file = folder.appendingPathComponent("notebook.json")
            let initial = NotebookStore(file: file)
            try initial.save(source: "Original", analysis: Analysis(translation: "合成测试", expressions: []))
            let originalID = initial.entries[0].id
            var writers: [Process] = []
            defer {
                for process in writers where process.isRunning { process.terminate(); process.waitUntilExit() }
            }
            for label in ["A", "B"] { writers.append(try worker(["--save", folder.path, label])) }
            let deadline = ProcessInfo.processInfo.systemUptime + 5
            while !["A", "B"].allSatisfy({ manager.fileExists(atPath: folder.appendingPathComponent("ready-" + $0).path) }) {
                try check(writers.allSatisfy(\.isRunning) && ProcessInfo.processInfo.systemUptime < deadline, "both writers load before release")
                Thread.sleep(forTimeInterval: 0.005)
            }
            try Data().write(to: folder.appendingPathComponent("release"))
            while writers.contains(where: \.isRunning) {
                try check(ProcessInfo.processInfo.systemUptime < deadline, "simultaneous writes finish within the fixture budget")
                Thread.sleep(forTimeInterval: 0.005)
            }
            for process in writers { process.waitUntilExit(); try check(process.terminationStatus == 0, "writer exits cleanly") }
            let outcomes = try ["A", "B"].map { try String(contentsOf: folder.appendingPathComponent("result-" + $0), encoding: .utf8) }
            try check(outcomes.sorted() == ["REJECTED", "SAVED"], "only one same-snapshot writer can report success")
            let reopened = NotebookStore(file: file)
            let winner = outcomes[0] == "SAVED" ? "A" : "B"
            try check(reopened.entries.count == 2 && reopened.entries[0].source == winner
                      && reopened.entries[1].id == originalID, "disk retains original and exactly the acknowledged new favorite")
        }
        print("PASS: four simultaneous actual-store writer pairs reject unacknowledged overwrite")
    }
}
