import Foundation

@main enum DeckBench {
    static func main() {
        let word = Analysis.Vocabulary(word: "cafe\u{301}", partOfSpeech: "noun", meaning: "释义")
        let phrase = Analysis.Expression(phrase: "sample", meaning: "释义", usage: "practice", example: "example")
        let analysis = Analysis(translation: "译文", expressions: Array(repeating: phrase, count: 5),
                                vocabulary: Array(repeating: word, count: 20))
        let entries = (0..<3000).map { SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: Double($0)),
            source: "Synthetic sentence \($0)", analysis: analysis) }
        for mode in NotebookReviewSession.Mode.allCases {
            for id in [nil, entries.last!.id] {
                var times = [Double]()
                for _ in 0..<5 {
                    let start = ProcessInfo.processInfo.systemUptime
                    let session = NotebookReviewSession(entries: entries, startingAt: id, mode: mode)!
                    times.append((ProcessInfo.processInfo.systemUptime-start)*1000)
                    precondition(session.currentID == (id ?? entries[0].id))
                    precondition(session.count == (mode == .sentences ? 3000 : mode == .vocabulary ? 60000 : 15000))
                }
                print(mode,id != nil,String(format:"%.3f",times.sorted()[2]))
            }
        }
    }
}
