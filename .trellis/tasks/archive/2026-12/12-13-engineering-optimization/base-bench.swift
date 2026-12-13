import Foundation

@main enum BaseBench {
    static func main() throws {
        let model = Analysis(translation: "合成", expressions: [], vocabulary: [.init(word: "test", partOfSpeech: "noun", meaning: "测试")])
        let entries = (0..<5000).map { SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: Double($0)), source: String(repeating: "cafe\u{301} ", count: 50), analysis: model) }
        let plan = try NotebookImport.plan(incoming: [], existing: entries)
        let decoded = try JSONDecoder().decode([SavedAnalysis].self, from: JSONEncoder().encode(entries))
        var changed = entries
        let last = entries.last!
        changed[entries.count-1] = SavedAnalysis(id: last.id, createdAt: last.createdAt, source: last.source.precomposedStringWithCanonicalMapping, analysis: model)
        for (name, values) in [("shared",entries),("decoded",decoded),("changed",changed)] {
            var times = [Double]()
            for _ in 0..<7 {
                let start = ProcessInfo.processInfo.systemUptime
                let matches = try plan.matchesExisting(values)
                times.append((ProcessInfo.processInfo.systemUptime-start)*1000)
                precondition(matches == (name != "changed"))
            }
            print(name, times.sorted()[3])
        }
    }
}
