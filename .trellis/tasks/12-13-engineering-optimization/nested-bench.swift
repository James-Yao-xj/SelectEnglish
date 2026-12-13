import Foundation
@main enum Nested {
    static func main() {
        let word = Analysis.Vocabulary(word: "ordinary", partOfSpeech: "noun", meaning: "释义")
        let phrase = Analysis.Expression(phrase: "sample", meaning: "样本", usage: "usage", example: "Try this")
        func entry(_ w: Int, _ e: Int) -> SavedAnalysis {
            SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 0), source: "Early match",
                analysis: Analysis(translation: "中文", expressions: Array(repeating: phrase, count: e),
                                   vocabulary: Array(repeating: word, count: w)))
        }
        for entries in [[entry(20000,0)], [entry(0,20000)], (0..<1000).map { _ in entry(8,5) }] {
            let cancel = entries.count == 1
            for query in cancel ? ["missing"] : ["missing","Early"] {
                for _ in 0..<4 {
                    var calls = 0
                    let start = ProcessInfo.processInfo.systemUptime
                    let result = NotebookSearch.results(in: entries, query: query) {
                        calls += 1
                        return !cancel || calls <= 2
                    }
                    let ms = (ProcessInfo.processInfo.systemUptime - start) * 1000
                    precondition(result.count == (query == "Early" ? entries.count : 0))
                    print(query,calls,String(format:"%.3f",ms))
                }
            }
        }
    }
}
