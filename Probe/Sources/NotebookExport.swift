import Foundation

/// Export saved records without settings, credentials or notebook mutation.
enum NotebookExport {
    enum Format: Equatable {
        case studyText, jsonBackup
        case reviewCards(mode: NotebookReviewSession.Mode, direction: NotebookReviewSession.Direction)

        var fileExtension: String {
            switch self {
            case .studyText: return "txt"
            case .jsonBackup: return "json"
            case .reviewCards: return "csv"
            }
        }
    }
    /// Format records in input order. This readable format is not a database backup.
    ///
    /// Original text is inserted unchanged. Record headings are not an import protocol.
    static func text(for entries: [SavedAnalysis]) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let records = entries.enumerated().map { index, entry in
            "收藏 \(index + 1)\n标识：\(entry.id.uuidString)\n保存时间：\(formatter.string(from: entry.createdAt))\n\n原文\n\(entry.source)\n\n\(entry.analysis.displayText)"
        }
        return "SelectEnglish 收藏导出\n共 \(entries.count) 条\n\n" + records.joined(separator: "\n\n--------------------\n\n") + "\n"
    }

    /// Encode the selected records. JSON uses the existing notebook array/date schema.
    static func data(for entries: [SavedAnalysis], format: Format) throws -> Data {
        switch format {
        case .studyText: return Data(text(for: entries).utf8)
        case .jsonBackup:
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(entries)
            guard data.count <= NotebookImport.maximumBytes else {
                throw AppError.message("JSON 备份超过单文件 50 MiB 上限，请缩小搜索范围分批导出。未覆盖目标文件。")
            }
            return data
        case .reviewCards(let mode, let direction):
            return try NotebookCardExport.data(for: entries, mode: mode, direction: direction)
        }
    }

    /// Atomically write outside the protected runtime directory. IO errors propagate.
    ///
    /// Call off main. Resolve symlinks and conservatively reject case variants of
    /// the data path. This check is not a sandbox against concurrent path changes.
    static func write(_ entries: [SavedAnalysis], to file: URL, format: Format = .studyText, protectedDirectory: URL) throws {
        try requireExternalDestination(file, protectedDirectory: protectedDirectory)
        try data(for: entries, format: format).write(to: file, options: .atomic)
    }

    /// Save the exact frozen deck, without reconstructing its records or changing its state.
    static func write(_ session: NotebookReviewSession, to file: URL, protectedDirectory: URL) throws {
        try requireExternalDestination(file, protectedDirectory: protectedDirectory)
        try NotebookCardExport.data(for: session).write(to: file, options: .atomic)
    }

    private static func requireExternalDestination(_ file: URL, protectedDirectory: URL) throws {
        let destination = file.standardizedFileURL.resolvingSymlinksInPath().pathComponents.map { $0.lowercased() }
        let protected = protectedDirectory.standardizedFileURL.resolvingSymlinksInPath().pathComponents.map { $0.lowercased() }
        guard !destination.starts(with: protected) else {
            throw AppError.message("请选择应用数据目录以外的位置导出，原收藏不会被覆盖。")
        }
    }
}
