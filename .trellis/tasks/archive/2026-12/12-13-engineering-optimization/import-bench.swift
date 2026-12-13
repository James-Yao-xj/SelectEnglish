import Foundation

@main enum ImportBench {
    static func main() throws {
        let analysis = Analysis(translation: "合成", expressions: [], vocabulary: [.init(word: "test", partOfSpeech: "noun", meaning: "测试")])
        let entries = (0..<5000).map { SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: Double($0)),
            source: String(repeating: "cafe\u{301} ", count: 50), analysis: analysis) }
        for incoming in [entries, []] {
            for _ in 0..<3 {
                let start = ProcessInfo.processInfo.systemUptime
                let plan = try NotebookImport.plan(incoming: incoming, existing: entries)
                let ms = (ProcessInfo.processInfo.systemUptime - start) * 1000
                precondition(plan.duplicateCount == incoming.count && plan.additions.isEmpty)
                print(incoming.count, "matches, milliseconds", ms)
            }
        }
    }
}
