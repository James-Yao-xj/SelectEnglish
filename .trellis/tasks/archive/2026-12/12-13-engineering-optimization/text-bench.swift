import Foundation
import CryptoKit

// One sample per process. Use /usr/bin/time -l to include peak resident memory.
@main enum TextBench {
    static func main() throws {
        let source = String(repeating: "A synthetic passage cafe\u{301} 🧑‍💻，\r\n", count: 96)
        let analysis = Analysis(translation: "译文\n", expressions: [], sentenceExplanation: "literal")
        let records = (0..<4096).map { index in
            SavedAnalysis(id: UUID(uuidString: String(format: "11111111-2222-3333-4444-%012d", index))!,
                createdAt: Date(timeIntervalSince1970: Double(index) + 0.125), source: source, analysis: analysis)
        }
        let start = ProcessInfo.processInfo.systemUptime
        let data = try NotebookExport.data(for: records, format: .studyText)
        let ms = (ProcessInfo.processInfo.systemUptime - start) * 1000
        print(String(format: "%.2f ms", ms), data.count, SHA256.hash(data: data))
    }
}
