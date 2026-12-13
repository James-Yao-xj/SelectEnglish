import Foundation

@main enum StoreBench {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("synthetic.json")
        let analysis = Analysis(translation: "合成示例", expressions: [],
            vocabulary: (0..<10).map { .init(word: "word\($0)", partOfSpeech: "noun", meaning: "synthetic meaning") },
            sentenceExplanation: "example")
        let source = String(repeating: "Synthetic text, cafe\u{301} 😀. ", count: 12)
        for n in [100, 5000] {
            let records = (0..<n).map { SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: Double($0)),
                                                   source: source, analysis: analysis) }
            let bytes = try JSONEncoder().encode(records)
            try bytes.write(to: file, options: .atomic)
            let store = NotebookStore(file: file)
            let other = try JSONEncoder().encode(Array(records.reversed()))
            precondition(bytes.count == other.count)
            for change in [false, true] {
                for index in 0..<6 {
                    let reversed = change && index.isMultiple(of: 2)
                    if change { try (reversed ? other : bytes).write(to: file, options: .atomic) }
                    let start = ProcessInfo.processInfo.systemUptime
                    store.reload()
                    let ms = (ProcessInfo.processInfo.systemUptime - start) * 1000
                    let expected = reversed ? Array(records.reversed()) : records
                    precondition(store.loadError == nil && expected.map(\.id) == store.entries.map(\.id))
                    print(n, bytes.count, change, String(format: "%.3f ms", ms))
                }
            }
            let after = try Data(contentsOf: file)
            precondition(after == bytes && !FileManager.default.fileExists(atPath: file.appendingPathExtension("lock").path))
        }
    }
}
