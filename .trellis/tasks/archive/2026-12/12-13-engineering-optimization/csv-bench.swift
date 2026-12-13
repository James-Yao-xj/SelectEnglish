import Foundation
import CryptoKit

@main enum CSVBench {
    static func main() throws {
        for unit in ["This sample contains decomposed cafe\u{301}, emoji 😀 and CRLF.\r\n", "Say \"\u{301}yes\" to \"three\" examples.\r\n", String(repeating: "\"", count: 48)] {
            let text = String(repeating: unit, count: 8)
            let sample = Analysis(translation: "演示 " + unit, expressions: [])
            let records = (0..<3500).map { _ in SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 0), source: text, analysis: sample) }
            let round = NotebookReviewSession(entries: records)!
            var bytes = Data()
            var ms: [Int] = []
            for _ in 0..<3 {
                let start = ProcessInfo.processInfo.systemUptime
                bytes = try NotebookCardExport.data(for: round)
                ms.append(Int((ProcessInfo.processInfo.systemUptime - start) * 1000))
            }
            print(bytes.count, SHA256.hash(data: bytes), ms)
        }
    }
}
