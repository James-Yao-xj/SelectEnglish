import Foundation
import Darwin

/// Native backup decoding, bounded explicit reads and additive plans. No writes or provider effects.
enum NotebookImport {
    /// Bound a single manually selected backup before JSON decoding (50 MiB).
    static let maximumBytes = 50 * 1_024 * 1_024

    enum Failure: Error, LocalizedError, Equatable {
        case tooLarge, invalidFormat, duplicateIdentifiers, conflictingIdentifiers, stalePreview
        case unreadableFile, notRegularFile, protectedLocation

        var errorDescription: String? {
            switch self {
            case .tooLarge: return "备份超过单文件 50 MiB 上限，请分批导出后导入。"
            case .invalidFormat: return "无法读取原生收藏 JSON 备份，请检查文件格式。未修改收藏。"
            case .duplicateIdentifiers: return "记录标识重复，无法安全导入。未修改收藏。"
            case .conflictingIdentifiers: return "备份与现有收藏包含同标识的不同内容，整批未导入。请保留两份原文件后检查。"
            case .stalePreview: return "收藏已在预览后改变，请重新预览再导入。未修改收藏。"
            case .unreadableFile: return "无法读取本地备份，请检查文件位置和读取权限。未修改收藏。"
            case .notRegularFile: return "请选择普通的本地 JSON 备份文件。未修改收藏。"
            case .protectedLocation: return "请选择应用数据目录以外的 JSON 备份，不直接读取应用数据文件。"
            }
        }
    }

    struct Plan {
        let additions: [SavedAnalysis]
        let duplicateCount: Int
        var totalCount: Int { additions.count + duplicateCount }
        private let existing: [SavedAnalysis]
        private let existingFingerprint: Data

        fileprivate init(additions: [SavedAnalysis], duplicateCount: Int, existing: [SavedAnalysis]) throws {
            self.additions = additions
            self.duplicateCount = duplicateCount
            self.existing = existing
            self.existingFingerprint = try NotebookImport.fingerprint(existing)
        }

        /// Fail closed if a preview no longer describes the current in-memory collection.
        func matchesExisting(_ entries: [SavedAnalysis]) throws -> Bool {
            guard existing.count == entries.count else { return false }
            if existing.isEmpty { return true }
            // The plan owns the immutable values. Compare storage only while both buffers
            // are alive; an edit detaches the array and requires the exact byte check.
            let shared = existing.withUnsafeBufferPointer { frozen in
                entries.withUnsafeBufferPointer { $0.baseAddress == frozen.baseAddress }
            }
            if shared { return true }
            return try NotebookImport.fingerprint(entries) == existingFingerprint
        }
    }

    /// Read an explicitly selected regular file off the UI thread, without unbounded allocation.
    /// The path guard prevents accidental runtime-data access, not concurrent filesystem attacks.
    static func read(from file: URL, protectedDirectory: URL,
                     checkCancellation: () throws -> Void = {}) throws -> [SavedAnalysis] {
        guard file.isFileURL && protectedDirectory.isFileURL else { throw Failure.unreadableFile }
        let source = file.standardizedFileURL.resolvingSymlinksInPath()
        let protected = protectedDirectory.standardizedFileURL.resolvingSymlinksInPath()
        guard !source.pathComponents.map({ $0.lowercased() }).starts(with: protected.pathComponents.map({ $0.lowercased() })) else {
            throw Failure.protectedLocation
        }
        // O_NONBLOCK avoids waiting for a FIFO writer before fstat can reject it.
        let descriptor = open(source.path, O_RDONLY | O_NONBLOCK | O_CLOEXEC)
        guard descriptor >= 0 else { throw Failure.unreadableFile }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        defer { try? handle.close() }
        var metadata = stat()
        guard fstat(descriptor, &metadata) == 0 else { throw Failure.unreadableFile }
        guard metadata.st_mode & S_IFMT == S_IFREG else { throw Failure.notRegularFile }
        guard metadata.st_size <= maximumBytes else { throw Failure.tooLarge }
        var data = Data()
        while data.count <= maximumBytes {
            try checkCancellation()
            let chunk: Data
            do { chunk = try handle.read(upToCount: min(65_536, maximumBytes + 1 - data.count)) ?? Data() }
            catch { throw Failure.unreadableFile }
            if chunk.isEmpty { break }
            data.append(chunk)
        }
        // Recheck the accumulated bound even if the file grew after fstat.
        return try decode(data, checkCancellation: checkCancellation)
    }

    /// Decode the existing array/date schema, including old optional learning fields.
    /// Do not revalidate history with live-model rules or normalize its text.
    static func decode(_ data: Data, checkCancellation: () throws -> Void = {}) throws -> [SavedAnalysis] {
        guard data.count <= maximumBytes else { throw Failure.tooLarge }
        try checkCancellation()
        let entries: [SavedAnalysis]
        do { entries = try JSONDecoder().decode([SavedAnalysis].self, from: data) }
        catch { throw Failure.invalidFormat }
        try requireUniqueIDs(entries, checkCancellation: checkCancellation)
        return entries
    }

    /// Preserve input order and multiplicity across different UUIDs; never overwrite or regenerate IDs.
    static func plan(incoming: [SavedAnalysis], existing: [SavedAnalysis],
                     checkCancellation: () throws -> Void = {}) throws -> Plan {
        try requireUniqueIDs(incoming, checkCancellation: checkCancellation)
        var byID = [UUID: Int](minimumCapacity: existing.count)
        for index in existing.indices {
            if index.isMultiple(of: 128) { try checkCancellation() }
            guard byID.updateValue(index, forKey: existing[index].id) == nil else { throw Failure.duplicateIdentifiers }
        }
        var additions: [SavedAnalysis] = []
        var duplicates = 0
        for entry in incoming {
            try checkCancellation()
            if let index = byID[entry.id] {
                // String equality folds canonical Unicode; compare encoded bytes instead.
                guard try fingerprint(entry) == fingerprint(existing[index]) else { throw Failure.conflictingIdentifiers }
                duplicates += 1
            } else { additions.append(entry) }
        }
        try checkCancellation()
        return try Plan(additions: additions, duplicateCount: duplicates, existing: existing)
    }

    private static func requireUniqueIDs(_ entries: [SavedAnalysis], checkCancellation: () throws -> Void) throws {
        try checkCancellation()
        var seen = Set<UUID>(minimumCapacity: entries.count)
        for index in entries.indices {
            if index > 0 && index.isMultiple(of: 128) { try checkCancellation() }
            guard seen.insert(entries[index].id).inserted else { throw Failure.duplicateIdentifiers }
        }
    }

    /// Sorted keys make recognized-field comparison stable while retaining raw string bytes.
    private static func fingerprint<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }
}
