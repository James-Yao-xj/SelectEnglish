import Foundation
import CryptoKit

@main enum Bench {
    static func main() throws {
        let n = Int(CommandLine.arguments[1])!
        let words = Array(repeating: Analysis.Vocabulary(word: "a", partOfSpeech: "n", meaning: "义"), count: n)
        let entry = SavedAnalysis(id: UUID(), createdAt: Date(), source: "a", analysis: Analysis(translation: "译", expressions: [], vocabulary: words))
        let base = NotebookReviewSession(entries: [entry], mode: .vocabulary)!
        for mode in ["csv", "ordered", "hole"] {
            var samples = [Double]()
            var digest = ""
            for _ in 0..<5 {
                var round = base
                let start = ProcessInfo.processInfo.systemUptime
                if mode == "csv" {
                    let data = try NotebookCardExport.data(for: round)
                    samples.append((ProcessInfo.processInfo.systemUptime-start)*1000)
                    digest = String(describing: SHA256.hash(data: data))
                    precondition(round.answer == nil && round.revealedCount == 0)
                } else {
                    if mode == "hole" { round.next() }
                    while true {
                        round.revealAnswer()
                        if !round.hasNext { break }
                        round.next()
                    }
                    if mode == "hole" {
                        precondition(round.revealedCount == n-1)
                        round.goToFirstUnrevealed()
                        round.revealAnswer()
                    }
                    samples.append((ProcessInfo.processInfo.systemUptime-start)*1000)
                    precondition(round.hasRevealedAll && round.firstUnrevealedIndex == nil && round.revealedCount == n)
                }
            }
            print(mode, n, samples.sorted()[2], digest)
        }
    }
}
