import Foundation

func check(_ condition: @autoclosure () -> Bool, _ message: String) throws {
    if !condition() { throw AppError.message("TEST FAILED: \(message)") }
}

@main struct NotebookExportChecks {
    static func main() throws {
        let literal = "# Heading\r\n```swift\n<script>not markup</script>\n\"quoted\"\tC++ & cafe\u{301} 😀\n--------------------"
        let current = SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 0), source: literal,
            analysis: Analysis(translation: "中文译文", expressions: [.init(phrase: "C++", meaning: "表达释义", usage: "<literal usage>", example: "A `literal` example.")],
                vocabulary: [.init(word: "café", partOfSpeech: "noun", meaning: "咖啡馆")], sentenceExplanation: "已有解析"))
        let legacy = SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 123),
            source: String(repeating: "😀", count: 10_001), analysis: Analysis(translation: "历史译文", expressions: []))
        let entries = [current, legacy]
        let text = NotebookExport.text(for: entries)
        let data = Data(text.utf8)
        try check(text.hasPrefix("SelectEnglish 收藏导出\n共 2 条\n"), "export declares exact record count")
        try check(data.range(of: Data(literal.utf8)) != nil, "literal Unicode, CRLF, quotes and code symbols survive as exact bytes")
        try check(data.range(of: Data(legacy.source.utf8)) != nil, "over-limit historical source is not truncated")
        for entry in entries {
            try check(text.contains(entry.id.uuidString) && data.range(of: Data(entry.analysis.displayText.utf8)) != nil,
                "all saved sections and identity are exported")
        }
        try check(text.contains("1970-01-01T00:00:00.000Z"), "saved date uses stable UTC format")
        try check(text.range(of: current.id.uuidString)!.lowerBound < text.range(of: legacy.id.uuidString)!.lowerBound, "record order is unchanged")
        try check(text.contains("此历史收藏未包含句意解析。"), "legacy fields are not invented")
        try check(NotebookExport.text(for: [legacy]).contains("共 1 条") && !NotebookExport.text(for: [legacy]).contains(current.id.uuidString), "subset export contains only selected records")
        // Both public accessors share a formatter. Pin its envelope independently.
        let emptyStudy = try NotebookExport.data(for: [], format: .studyText)
        try check(emptyStudy == Data("SelectEnglish 收藏导出\n共 0 条\n\n\n".utf8), "empty TXT includes its terminal newline")
        let expected = "SelectEnglish 收藏导出\n共 2 条\n\n"
            + "收藏 1\n标识：\(current.id.uuidString)\n保存时间：1970-01-01T00:00:00.000Z\n\n原文\n"
            + literal + "\n\n" + current.analysis.displayText
            + "\n\n--------------------\n\n"
            + "收藏 2\n标识：\(legacy.id.uuidString)\n保存时间：1970-01-01T00:02:03.000Z\n\n原文\n"
            + legacy.source + "\n\n" + legacy.analysis.displayText + "\n"
        try check(data == Data(expected.utf8), "exact TXT envelope, raw payloads, separator and final newline")

        // Exercise the production writer using only temporary files, never the user notebook.
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let liveDirectory = directory.appendingPathComponent("ApplicationData")
        try FileManager.default.createDirectory(at: liveDirectory, withIntermediateDirectories: true)
        let file = liveDirectory.appendingPathComponent("notebook.json")
        let original = try JSONEncoder().encode(entries)
        try original.write(to: file)
        let store = NotebookStore(file: file)
        let destination = directory.appendingPathComponent("study.txt")
        try NotebookExport.write(store.entries, to: destination, protectedDirectory: store.storageDirectory)
        let saved = try Data(contentsOf: destination)
        try check(saved == data && String(data: saved, encoding: .utf8) == text, "actual export writes exact UTF8 text")
        try NotebookExport.write([legacy], to: destination, protectedDirectory: store.storageDirectory)
        let replaced = try String(contentsOf: destination, encoding: .utf8)
        try check(replaced == NotebookExport.text(for: [legacy]), "explicit replacement contains the new snapshot only")
        var failed = false
        do { try NotebookExport.write(entries, to: directory, protectedDirectory: store.storageDirectory) }
        catch { failed = true }
        try check(failed, "unwritable directory destination reports failure")
        let after = try Data(contentsOf: file)
        try check(after == original && store.entries.map(\.id) == entries.map(\.id), "successful and failed exports preserve notebook disk and memory")
        try check(!FileManager.default.fileExists(atPath: file.appendingPathExtension("lock").path), "export never acquires a notebook write lock")

        let studyData = try NotebookExport.data(for: entries, format: .studyText)
        try check(studyData == data, "TXT format remains unchanged")
        let backup = directory.appendingPathComponent("backup.json")
        try NotebookExport.write(entries, to: backup, format: .jsonBackup, protectedDirectory: store.storageDirectory)
        let reopened = NotebookStore(file: backup)
        try check(reopened.loadError == nil && reopened.entries.map(\.id) == entries.map(\.id), "actual notebook reader reopens JSON backup with record order and IDs")
        for (restored, entry) in zip(reopened.entries, entries) {
            try check(restored.createdAt == entry.createdAt && restored.analysis == entry.analysis
                && Array(restored.source.utf8) == Array(entry.source.utf8), "backup roundtrip preserves dates, full analysis and exact source bytes")
        }
        let backupBytes = try Data(contentsOf: backup)
        let objects = try JSONSerialization.jsonObject(with: backupBytes) as! [[String: Any]]
        try check(Set(objects[0].keys) == Set(["id", "createdAt", "source", "analysis"]), "JSON contains native record fields without config or metadata wrapper")
        let oldAnalysis = objects[1]["analysis"] as! [String: Any]
        try check(oldAnalysis["vocabulary"] == nil && oldAnalysis["sentenceExplanation"] == nil, "historical omissions remain omitted in backup")
        let fractional = SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 1_700_000_000.123456),
            source: "Fractional timestamp", analysis: legacy.analysis)
        let fractionalData = try NotebookExport.data(for: [fractional], format: .jsonBackup)
        let fractionalRoundtrip = try JSONDecoder().decode([SavedAnalysis].self, from: fractionalData)
        try check(fractionalRoundtrip[0].createdAt == fractional.createdAt, "native JSON preserves fractional saved dates")
        let emptyData = try NotebookExport.data(for: [], format: .jsonBackup)
        let emptyRecords = try JSONDecoder().decode([SavedAnalysis].self, from: emptyData)
        try check(emptyRecords.isEmpty, "pure backup formatter supports an empty native array")
        try NotebookExport.write([legacy], to: backup, format: .jsonBackup, protectedDirectory: store.storageDirectory)
        try check(NotebookStore(file: backup).entries.map(\.id) == [legacy.id], "filtered backup contains only chosen records")

        // A backup must not bypass notebook write protection by selecting its data path.
        let lock = file.appendingPathExtension("lock")
        try Data().write(to: lock)
        let privateDirectory = liveDirectory.appendingPathComponent("Private")
        try FileManager.default.createDirectory(at: privateDirectory, withIntermediateDirectories: true)
        let fakeKey = privateDirectory.appendingPathComponent("api-key")
        let fakeKeyBytes = Data("synthetic-private-file-only".utf8)
        try fakeKeyBytes.write(to: fakeKey)
        let alias = directory.appendingPathComponent("alias")
        try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: liveDirectory)
        let link = directory.appendingPathComponent("linked-backup.json")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: file)
        for target in [file, lock, fakeKey, alias.appendingPathComponent("notebook.json"), link,
                       directory.appendingPathComponent("APPLICATIONDATA/notebook.json"),
                       directory.appendingPathComponent("outside/../ApplicationData/notebook.json")] {
            var blocked = false
            do { try NotebookExport.write([legacy], to: target, format: .jsonBackup, protectedDirectory: store.storageDirectory) }
            catch { blocked = error.localizedDescription.contains("应用数据目录以外") }
            try check(blocked, "data-directory aliases and protected files reject before export write")
        }
        let originalAfter = try Data(contentsOf: file)
        let keyAfter = try Data(contentsOf: fakeKey)
        let lockAfter = try Data(contentsOf: lock)
        try check(originalAfter == original && keyAfter == fakeKeyBytes && lockAfter.isEmpty
            && store.entries.map(\.id) == entries.map(\.id), "blocked export preserves notebook, lock, synthetic private file and memory")
        let sibling = directory.appendingPathComponent("ApplicationDatabase")
        try FileManager.default.createDirectory(at: sibling, withIntermediateDirectories: true)
        let siblingBackup = sibling.appendingPathComponent("backup.json")
        try NotebookExport.write(entries, to: siblingBackup, format: .jsonBackup, protectedDirectory: store.storageDirectory)
        try check(NotebookStore(file: siblingBackup).entries.count == entries.count, "component boundary allows unrelated sibling directory prefixes")
        // A successful native backup must fit the existing import protocol, including formatting.
        let empty = SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 123), source: "",
            analysis: Analysis(translation: "Synthetic boundary", expressions: []))
        let overhead = try NotebookExport.data(for: [empty], format: .jsonBackup).count
        let payloadSize = NotebookImport.maximumBytes - overhead
        do {
            let boundary = SavedAnalysis(id: empty.id, createdAt: empty.createdAt,
                source: String(repeating: "x", count: payloadSize), analysis: empty.analysis)
            let bytes = try NotebookExport.data(for: [boundary], format: .jsonBackup)
            try check(bytes.count == NotebookImport.maximumBytes, "JSON export accepts exact import byte bound including formatting")
            let restored = try NotebookImport.decode(bytes)
            try check(restored.count == 1 && restored[0].id == boundary.id
                && restored[0].source.utf8.count == payloadSize, "exact-bound exported JSON is accepted by production import without truncation")
        }
        do {
            let over = SavedAnalysis(id: empty.id, createdAt: empty.createdAt,
                source: String(repeating: "x", count: payloadSize + 1), analysis: empty.analysis)
            let sentinel = Data("Existing backup must survive".utf8)
            let protectedTarget = directory.appendingPathComponent("preserved-backup.json")
            try sentinel.write(to: protectedTarget)
            var rejected = false
            do { try NotebookExport.write([over], to: protectedTarget, format: .jsonBackup, protectedDirectory: store.storageDirectory) }
            catch let error as AppError { rejected = error.localizedDescription.contains("50 MiB") && error.localizedDescription.contains("分批导出") }
            let afterFailure = try Data(contentsOf: protectedTarget)
            let notebookAfterFailure = try Data(contentsOf: file)
            try check(rejected && afterFailure == sentinel && notebookAfterFailure == original
                && store.entries.map(\.id) == entries.map(\.id), "over-limit JSON fails before replacing target and preserves notebook bytes/memory")
        }
        print("Notebook export checks passed")
    }
}
