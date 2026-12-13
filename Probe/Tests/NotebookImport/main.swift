import Foundation
import Darwin

func check(_ condition: @autoclosure () -> Bool, _ message: String) throws {
    if !condition() { throw AppError.message("TEST FAILED: \(message)") }
}
func fails(_ expected: NotebookImport.Failure, _ action: () throws -> Void) throws {
    do { try action(); throw AppError.message("TEST FAILED: expected \(expected)") }
    catch let failure as NotebookImport.Failure { try check(failure == expected, "specific import failure") }
}

@main struct NotebookImportChecks {
    static func main() throws {
        if CommandLine.arguments.count == 4 && CommandLine.arguments[1] == "--nonregular" {
            try fails(.notRegularFile) {
                _ = try NotebookImport.read(from: URL(fileURLWithPath: CommandLine.arguments[2]),
                    protectedDirectory: URL(fileURLWithPath: CommandLine.arguments[3]))
            }
            return
        }
        let historical = SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 123.123456),
            source: "  cafe\u{301}\n<speak>literal</speak> 😀  ",
            analysis: Analysis(translation: "旧译文", expressions: []))
        let long = SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 456),
            source: String(repeating: "😀", count: 10_001),
            analysis: Analysis(translation: "", expressions: [], vocabulary: [], sentenceExplanation: ""))
        let sameContentNewID = SavedAnalysis(id: UUID(), createdAt: historical.createdAt,
            source: historical.source, analysis: historical.analysis)
        let encoded = try NotebookExport.data(for: [historical, long, sameContentNewID], format: .jsonBackup)
        let decoded = try NotebookImport.decode(encoded)
        try check(decoded.map(\.id) == [historical.id, long.id, sameContentNewID.id]
            && decoded[0].createdAt == historical.createdAt
            && Data(decoded[0].source.utf8) == Data(historical.source.utf8)
            && decoded[0].analysis.vocabulary == nil && decoded[1].analysis.vocabulary == []
            && decoded[1].source.utf16.count > SelectedTextLimit.maximumUTF16Units,
            "native export decodes IDs/order/fractional dates/raw Unicode/history without live validation or truncation")
        let plan = try NotebookImport.plan(incoming: decoded, existing: [historical])
        try check(plan.totalCount == 3 && plan.duplicateCount == 1
            && plan.additions.map(\.id) == [long.id, sameContentNewID.id],
            "exact duplicate skipped; different UUID with same content stays a distinct addition in file order")
        let matches = try plan.matchesExisting([historical])
        let changed = try plan.matchesExisting([historical, sameContentNewID])
        try check(matches && !changed, "plan binds to exact existing collection without mutating it")
        let allDuplicates = try NotebookImport.plan(incoming: [historical], existing: [historical])
        try check(allDuplicates.additions.isEmpty && allDuplicates.duplicateCount == 1, "repeated import is a no-addition plan")
        let empty = try NotebookImport.plan(incoming: NotebookImport.decode(Data("[]".utf8)), existing: [])
        try check(empty.totalCount == 0 && empty.additions.isEmpty, "empty backup has an honest no-op preview")
        for text in ["", "{}", "null", "[1]", "[{\"source\":\"private-source\"}]", "not-json-private-source"] {
            try fails(.invalidFormat) { _ = try NotebookImport.decode(Data(text.utf8)) }
        }
        try fails(.duplicateIdentifiers) { _ = try NotebookImport.decode(JSONEncoder().encode([historical, historical])) }
        try fails(.duplicateIdentifiers) { _ = try NotebookImport.plan(incoming: [historical, historical], existing: []) }
        try fails(.duplicateIdentifiers) { _ = try NotebookImport.plan(incoming: [], existing: [historical, historical]) }
        let nfc = SavedAnalysis(id: historical.id, createdAt: historical.createdAt,
            source: historical.source.precomposedStringWithCanonicalMapping, analysis: historical.analysis)
        try fails(.duplicateIdentifiers) { _ = try NotebookImport.plan(incoming: [nfc], existing: [historical, historical]) }
        try fails(.duplicateIdentifiers) { _ = try NotebookImport.plan(incoming: [nfc, nfc], existing: [historical]) }
        let prefix = (0..<16).map { _ in SavedAnalysis(id: UUID(), createdAt: historical.createdAt,
            source: historical.source, analysis: historical.analysis) }
        var comparisons = 0
        do {
            _ = try NotebookImport.plan(incoming: prefix + [nfc], existing: prefix + [historical]) {
                comparisons += 1
                if comparisons == 8 { throw CancellationError() }
            }
            throw AppError.message("TEST FAILED: cancellation must preempt the trailing conflict")
        } catch is CancellationError {}
        do {
            _ = try NotebookImport.decode(Data("invalid".utf8)) { throw CancellationError() }
            throw AppError.message("TEST FAILED: cancellation must preempt decoding")
        } catch is CancellationError {}
        try check(nfc.source == historical.source && Data(nfc.source.utf8) != Data(historical.source.utf8), "fixture distinguishes canonical equality from byte equality")
        let changedDate = SavedAnalysis(id: historical.id, createdAt: Date(timeIntervalSince1970: 999),
            source: historical.source, analysis: historical.analysis)
        let changedOmission = SavedAnalysis(id: historical.id, createdAt: historical.createdAt,
            source: historical.source, analysis: Analysis(translation: "旧译文", expressions: [], vocabulary: []))
        let changedMeaning = SavedAnalysis(id: historical.id, createdAt: historical.createdAt,
            source: historical.source, analysis: Analysis(translation: "Different meaning", expressions: []))
        for conflict in [nfc, changedDate, changedOmission, changedMeaning] {
            try fails(.conflictingIdentifiers) { _ = try NotebookImport.plan(incoming: [long, conflict], existing: [historical]) }
            let stillMatches = try plan.matchesExisting([conflict])
            try check(!stillMatches, "preview becomes stale after any recognized field or raw Unicode bytes change")
        }
        var current = [long, historical]
        let frozen = try NotebookImport.plan(incoming: [sameContentNewID], existing: current)
        let unchanged = try frozen.matchesExisting(current)
        current[1] = nfc
        let edited = try frozen.matchesExisting(current)
        current[1] = historical
        let restored = try frozen.matchesExisting(current)
        let redecoded = try frozen.matchesExisting(NotebookImport.decode(JSONEncoder().encode(current)))
        try check(unchanged && !edited && restored && redecoded,
            "frozen snapshot survives same-size raw edits, restoration and independent decoding")
        let ordered = try NotebookImport.plan(incoming: [], existing: [historical, long])
        let reordered = try ordered.matchesExisting([long, historical])
        try check(!reordered, "preview detects existing record order changes")
        var exactLimit = Data("[]".utf8)
        exactLimit.append(Data(repeating: 32, count: NotebookImport.maximumBytes - exactLimit.count))
        let exactEntries = try NotebookImport.decode(exactLimit)
        try check(exactEntries.isEmpty, "exact 50 MiB valid JSON is accepted; limit is inclusive")
        try fails(.tooLarge) { _ = try NotebookImport.decode(Data(repeating: 0, count: NotebookImport.maximumBytes + 1)) }
        for failure in [NotebookImport.Failure.tooLarge, .invalidFormat, .duplicateIdentifiers, .conflictingIdentifiers,
                        .stalePreview, .unreadableFile, .notRegularFile, .protectedLocation] {
            try check(!failure.localizedDescription.contains("private-source"), "fixed import errors do not echo backup content")
        }

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let protected = directory.appendingPathComponent("app-data")
        try FileManager.default.createDirectory(at: protected.appendingPathComponent("child"), withIntermediateDirectories: true)
        let privateFixture = protected.appendingPathComponent("private.json")
        try encoded.write(to: privateFixture)
        let selectedFile = directory.appendingPathComponent("selected.json")
        try encoded.write(to: selectedFile)
        let readEntries = try NotebookImport.read(from: selectedFile, protectedDirectory: protected)
        let selectedAfter = try Data(contentsOf: selectedFile)
        try check(readEntries.map(\.id) == decoded.map(\.id) && Data(readEntries[0].source.utf8) == Data(historical.source.utf8)
            && selectedAfter == encoded, "regular selected backup reads literal native history without rewriting source")
        let exactFile = directory.appendingPathComponent("exact-limit.json")
        try exactLimit.write(to: exactFile)
        var checkpoints = 0
        do {
            _ = try NotebookImport.read(from: exactFile, protectedDirectory: protected) {
                checkpoints += 1
                if checkpoints == 5 { throw CancellationError() }
            }
            throw AppError.message("TEST FAILED: cancellation must interrupt multi-chunk reading")
        } catch is CancellationError {}
        let readExact = try NotebookImport.read(from: exactFile, protectedDirectory: protected)
        try check(readExact.isEmpty, "reader accepts exact50MiB valid file across many chunks")
        let sparseFile = directory.appendingPathComponent("oversized.json")
        try check(FileManager.default.createFile(atPath: sparseFile.path, contents: Data()), "sparse fixture creates")
        let sparse = try FileHandle(forWritingTo: sparseFile)
        try sparse.truncate(atOffset: UInt64(NotebookImport.maximumBytes + 1))
        try sparse.close()
        try fails(.tooLarge) { _ = try NotebookImport.read(from: sparseFile, protectedDirectory: protected) }
        try fails(.unreadableFile) { _ = try NotebookImport.read(from: URL(string: "https://example.invalid/backup.json")!, protectedDirectory: protected) }
        try fails(.unreadableFile) { _ = try NotebookImport.read(from: directory.appendingPathComponent("missing.json"), protectedDirectory: protected) }
        try fails(.notRegularFile) { _ = try NotebookImport.read(from: directory, protectedDirectory: protected) }
        for source in [privateFixture, protected.appendingPathComponent("missing.json"),
                       URL(fileURLWithPath: privateFixture.path.uppercased())] {
            try fails(.protectedLocation) { _ = try NotebookImport.read(from: source, protectedDirectory: protected) }
        }
        let alias = directory.appendingPathComponent("alias.json")
        try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: privateFixture)
        try fails(.protectedLocation) { _ = try NotebookImport.read(from: alias, protectedDirectory: protected) }
        let directoryAlias = directory.appendingPathComponent("link")
        try FileManager.default.createSymbolicLink(at: directoryAlias, withDestinationURL: protected.appendingPathComponent("child"))
        let dotAlias = URL(fileURLWithPath: directoryAlias.path + "/../private.json")
        try fails(.protectedLocation) { _ = try NotebookImport.read(from: dotAlias, protectedDirectory: protected) }
        let protectedAlias = directory.appendingPathComponent("data-alias")
        try FileManager.default.createSymbolicLink(at: protectedAlias, withDestinationURL: protected)
        try fails(.protectedLocation) { _ = try NotebookImport.read(from: privateFixture, protectedDirectory: protectedAlias) }
        let sibling = directory.appendingPathComponent("app-data-copy")
        try FileManager.default.createDirectory(at: sibling, withIntermediateDirectories: false)
        let siblingFile = sibling.appendingPathComponent("backup.json")
        try encoded.write(to: siblingFile)
        let siblingEntries = try NotebookImport.read(from: siblingFile, protectedDirectory: protected)
        let privateAfter = try Data(contentsOf: privateFixture)
        try check(siblingEntries.count == 3 && privateAfter == encoded, "component guard allows sibling prefixes and preserves private fixture bytes")
        if geteuid() != 0 {
            let unreadable = directory.appendingPathComponent("unreadable.json")
            try encoded.write(to: unreadable)
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: unreadable.path) }
            try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: unreadable.path)
            try fails(.unreadableFile) { _ = try NotebookImport.read(from: unreadable, protectedDirectory: protected) }
        }
        let fifo = directory.appendingPathComponent("pipe.json")
        try check(mkfifo(fifo.path, 0o600) == 0, "temporary FIFO creates")
        // Bound this subprocess so a regression to blocking open cannot hang the suite.
        let worker = Process()
        worker.executableURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
        worker.arguments = ["--nonregular", fifo.path, protected.path]
        try worker.run()
        defer { if worker.isRunning { worker.terminate(); worker.waitUntilExit() } }
        let deadline = ProcessInfo.processInfo.systemUptime + 5
        while worker.isRunning && ProcessInfo.processInfo.systemUptime < deadline { Thread.sleep(forTimeInterval: 0.005) }
        try check(!worker.isRunning, "FIFO rejection finishes without waiting for a writer")
        worker.waitUntilExit()
        try check(worker.terminationStatus == 0, "FIFO source rejected as nonregular")

        let file = directory.appendingPathComponent("notebook.json")
        let original = try JSONEncoder().encode([historical])
        try original.write(to: file)
        let store = NotebookStore(file: file)
        let preview = try NotebookImport.plan(incoming: decoded, existing: store.entries)
        let after = try Data(contentsOf: file)
        try check(preview.additions.count == 2 && store.entries.map(\.id) == [historical.id] && after == original
            && !FileManager.default.fileExists(atPath: file.appendingPathExtension("lock").path),
            "pure decode/plan leave actual temporary notebook bytes/memory/sidecar unchanged")
        let duplicateBeforeWrite = try NotebookImport.plan(incoming: [historical], existing: store.entries)
        let duplicateBeforeCount = try store.applyImport(duplicateBeforeWrite)
        let beforeWriteBytes = try Data(contentsOf: file)
        try check(duplicateBeforeCount == 0 && beforeWriteBytes == original
            && !FileManager.default.fileExists(atPath: file.appendingPathExtension("lock").path),
            "all-duplicate import on a read-only store never creates a sidecar or replaces bytes")
        let importedCount = try store.applyImport(preview)
        let reopened = NotebookStore(file: file)
        try check(importedCount == 2 && store.entries.map(\.id) == [historical.id, long.id, sameContentNewID.id]
            && reopened.entries.map(\.id) == store.entries.map(\.id)
            && Data(reopened.entries[0].source.utf8) == Data(historical.source.utf8)
            && reopened.entries[0].createdAt == historical.createdAt
            && reopened.entries[0].analysis.vocabulary == nil && reopened.entries[1].analysis.vocabulary == [],
            "apply appends all additions once, preserves existing/incoming order and raw/history/date fields on reopen")
        let committed = try Data(contentsOf: file)
        let lock = file.appendingPathExtension("lock")
        let lockAttributes = try FileManager.default.attributesOfItem(atPath: lock.path)
        let duplicatePlan = try NotebookImport.plan(incoming: decoded, existing: store.entries)
        let duplicateCount = try store.applyImport(duplicatePlan)
        let afterDuplicate = try Data(contentsOf: file)
        let afterLockAttributes = try FileManager.default.attributesOfItem(atPath: lock.path)
        try check(duplicateCount == 0 && afterDuplicate == committed
            && lockAttributes[.modificationDate] as? Date == afterLockAttributes[.modificationDate] as? Date,
            "all-duplicate apply is a no-write no-op")
        try fails(.stalePreview) { _ = try store.applyImport(preview) }
        let beforeSave = try NotebookImport.plan(incoming: [historical], existing: store.entries)
        try store.save(source: "Saved during preview", analysis: historical.analysis)
        try fails(.stalePreview) { _ = try store.applyImport(beforeSave) }
        let beforeDelete = try NotebookImport.plan(incoming: [], existing: store.entries)
        try store.delete(id: long.id)
        try fails(.stalePreview) { _ = try store.applyImport(beforeDelete) }

        let absent = directory.appendingPathComponent("absent/notebook.json")
        let emptyStore = NotebookStore(file: absent)
        let emptyPlan = try NotebookImport.plan(incoming: [], existing: [])
        let emptyCount = try emptyStore.applyImport(emptyPlan)
        try check(emptyCount == 0 && !FileManager.default.fileExists(atPath: absent.deletingLastPathComponent().path),
            "empty apply does not even create the data directory or lock")

        let externalFile = directory.appendingPathComponent("external.json")
        try original.write(to: externalFile)
        let externalStore = NotebookStore(file: externalFile)
        let externalPlan = try NotebookImport.plan(incoming: [long], existing: externalStore.entries)
        let externalBytes = try JSONEncoder().encode([historical, sameContentNewID])
        try externalBytes.write(to: externalFile)
        do { _ = try externalStore.applyImport(externalPlan); throw AppError.message("accepted external overwrite") }
        catch { try check(error.localizedDescription.contains("其他程序修改"), "external change rejected by existing persisted byte guard") }
        let afterExternal = try Data(contentsOf: externalFile)
        try check(afterExternal == externalBytes && externalStore.entries.map(\.id) == [historical.id],
            "external change leaves exact bytes and old readable memory intact")
        externalStore.reload()
        try fails(.stalePreview) { _ = try externalStore.applyImport(externalPlan) }
        let repairedPlan = try NotebookImport.plan(incoming: [long], existing: externalStore.entries)
        let repairedCount = try externalStore.applyImport(repairedPlan)
        try check(repairedCount == 1 && NotebookStore(file: externalFile).entries.count == 3,
            "explicit reload and fresh preview permit safe retry")

        let beforeDamage = try NotebookImport.plan(incoming: [], existing: externalStore.entries)
        let damaged = Data("synthetic broken notebook".utf8)
        try damaged.write(to: externalFile)
        externalStore.reload()
        do { _ = try externalStore.applyImport(beforeDamage); throw AppError.message("ignored load error") }
        catch { try check(error.localizedDescription.contains("无法读取"), "loadError blocks even no-op import") }
        let afterDamage = try Data(contentsOf: externalFile)
        try check(afterDamage == damaged && externalStore.entries.count == 3, "failed reload retains readable memory and damaged file")

        // An actual atomic write failure must not consume a preview or publish additions.
        if geteuid() != 0 {
            let failureDirectory = directory.appendingPathComponent("write-failure")
            try FileManager.default.createDirectory(at: failureDirectory, withIntermediateDirectories: false)
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: failureDirectory.path) }
            let failureFile = failureDirectory.appendingPathComponent("notebook.json")
            try original.write(to: failureFile)
            let failureStore = NotebookStore(file: failureFile)
            // Precreate lock so parent permissions fail the atomic data replacement, not lock open.
            try Data().write(to: failureFile.appendingPathExtension("lock"))
            let failurePlan = try NotebookImport.plan(incoming: [long, sameContentNewID], existing: failureStore.entries)
            try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: failureDirectory.path)
            var didFail = false
            do { _ = try failureStore.applyImport(failurePlan) } catch { didFail = true }
            let failedBytes = try Data(contentsOf: failureFile)
            try check(didFail && failedBytes == original && failureStore.entries.map(\.id) == [historical.id],
                "failed real atomic import preserves bytes/memory with no partial additions")
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: failureDirectory.path)
            let retryCount = try failureStore.applyImport(failurePlan)
            try check(retryCount == 2 && NotebookStore(file: failureFile).entries.count == 3, "same unconsumed preview retries after file permission repair")
        } else { print("SKIP: root bypasses temporary directory write-permission regression") }
        print("Notebook import decode/preview/atomic apply checks passed (temporary stores; no native file panel)")
    }
}
