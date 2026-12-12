import Foundation

// Bounded synthetic core timings only. No app/UI, user files, storage or providers.
@main struct ReviewScale {
    static func main() throws {
        var checksum = 0
        for count in [1_000, 5_000] {
            let words = (0..<20).map { Analysis.Vocabulary(word: "word\($0)", partOfSpeech: "noun", meaning: "saved meaning \($0)") }
            let expressions = (0..<5).map { Analysis.Expression(phrase: "phrase \($0)", meaning: "saved meaning", usage: "saved usage", example: "saved example") }
            let source = String(repeating: "Synthetic context cafe\u{301} with ordinary English. ", count: 9)
            let entries = (0..<count).map { index in
                SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: Double(index)), source: source,
                    analysis: Analysis(translation: "saved translation", expressions: expressions, vocabulary: words))
            }
            let encodedSize = try JSONEncoder().encode(entries).count
            print("records=\(count), sourceUTF8=\(source.utf8.count), encodedBytes=\(encodedSize)")
            for mode in [NotebookReviewSession.Mode.vocabulary, .expressions] {
                for size in [NotebookReviewSession.RoundSize.all, .ten] {
                    for position in [0, count / 2, count - 1] {
                        var samples: [String] = []
                        for _ in 0..<3 {
                            let start = ProcessInfo.processInfo.systemUptime
                            let session = NotebookReviewSession(entries: entries, startingAt: entries[position].id, mode: mode, size: size)!
                            let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1_000
                            checksum += session.count + session.index
                            samples.append(String(format: "%.2f", elapsed))
                        }
                        print("\(mode) \(size) startRecord=\(position): ms=[\(samples.joined(separator: ","))]")
                    }
                }
            }
        }
        print("checksum=\(checksum)")
    }
}
