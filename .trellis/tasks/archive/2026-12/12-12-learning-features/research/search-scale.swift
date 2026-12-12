import Foundation

/// Measure only synthetic search work, without AppKit, user files or network.
@main struct SearchScale {
    static func main() {
        let analysis = Analysis(translation: "学习例句中的已有中文释义。", expressions: [
            .init(phrase: "in stride", meaning: "从容应对", usage: "已有用法说明。", example: "She took the change in stride.")], vocabulary: [
            .init(word: "learning", partOfSpeech: "noun", meaning: "学习"),
            .init(word: "café", partOfSpeech: "noun", meaning: "咖啡馆")], sentenceExplanation: "已有句意解析。")
        for count in [1_000, 5_000] {
            let entries = (0..<count).map { index in
                SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: Double(index)),
                    source: "Synthetic learning record \(index). " + String(repeating: "A cafe\u{301} offers a calm place to read and learn. ", count: 8), analysis: analysis)
            }
            for query in ["learning", "CAFÉ", "absent-query"] {
                let start = DispatchTime.now().uptimeNanoseconds
                let results = NotebookSearch.results(in: entries, query: query)
                let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
                print("records=\(count) query=\(query) matches=\(results.count) milliseconds=\(String(format: "%.2f", elapsed))")
            }
        }
    }
}
