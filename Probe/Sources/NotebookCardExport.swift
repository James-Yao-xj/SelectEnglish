import Foundation

/// Portable Q/A study material from saved cards, not a notebook restore protocol.
enum NotebookCardExport {
    static let maximumBytes = 50 * 1_024 * 1_024

    /// Bound accumulated output; a smaller budget permits deterministic boundary tests.
    /// Fixed cell headings keep formula-looking material literal at the start of each cell.
    static func data(for entries: [SavedAnalysis], mode: NotebookReviewSession.Mode,
                     direction: NotebookReviewSession.Direction, byteLimit: Int = NotebookCardExport.maximumBytes) throws -> Data {
        guard let round = NotebookReviewSession(entries: entries, mode: mode, direction: direction) else {
            throw AppError.message("当前模式和方向没有可导出的问答卡，请切换后重试。")
        }
        return try data(for: round, byteLimit: byteLimit)
    }

    /// Export this exact deck from its beginning, including full answers in the copy only.
    /// Short, marked and shuffled snapshots are not reconstructed from source records.
    static func data(for session: NotebookReviewSession,
                     byteLimit: Int = NotebookCardExport.maximumBytes) throws -> Data {
        var round = session.restartedRound()
        var output = Data()
        func sizeError() -> AppError { .message("问答卡 CSV 超出导出大小上限，请减少卡片数量或缩小搜索范围后重试。") }
        func append(_ bytes: Data) throws {
            guard bytes.count <= byteLimit - output.count else { throw sizeError() }
            output.append(bytes)
        }
        func appendCell(_ text: String) throws {
            let remaining = byteLimit - output.count
            guard remaining >= 2, text.utf8.count <= remaining - 2 else { throw sizeError() }
            // CSV quotes are protocol delimiters, even inside a Unicode grapheme.
            var value = text
            let hasQuote = value.withUTF8 { memchr($0.baseAddress, 0x22, $0.count) != nil }
            if hasQuote {
                value = text.replacingOccurrences(of: "\"", with: "\"\"", options: .literal)
            }
            guard value.utf8.count <= remaining - 2 else { throw sizeError() }
            output.append(0x22)
            output.append(contentsOf: value.utf8)
            output.append(0x22)
        }
        try append(Data("\"Question\",\"Answer\"\r\n".utf8))
        while true {
            try appendCell("Question\n" + round.prompt)
            try append(Data(",".utf8))
            round.revealAnswer()
            try appendCell("Answer\n" + round.answer!)
            try append(Data("\r\n".utf8))
            guard round.hasNext else { break }
            round.next()
        }
        return output
    }
}
