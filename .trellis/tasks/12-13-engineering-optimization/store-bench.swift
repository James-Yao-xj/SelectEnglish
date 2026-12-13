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
            for _ in 0..<3 {
                let start = ProcessInfo.processInfo.systemUptime
                let store = NotebookStore(file: file)
                let ms = (ProcessInfo.processInfo.systemUptime - start) * 1000
                precondition(store.loadError == nil && records.map(\.id) == store.entries.map(\.id))
                print(n, bytes.count, String(format: "%.2f ms", ms))
            }
            let after = try Data(contentsOf: file)
            precondition(after == bytes && !FileManager.default.fileExists(atPath: file.appendingPathExtension("lock").path))
        }
    }
}
