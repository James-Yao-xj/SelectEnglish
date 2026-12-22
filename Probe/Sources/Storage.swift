import Foundation
import Darwin

/// Keep the API key in a private per-user file outside the repository.
enum KeyStore {
    /// One queue keeps async local reads ordered without blocking the UI.
    private static let readQueue = DispatchQueue(label: "com.selectenglish.credential-read")

    private static var applicationFile: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SelectEnglish/Private/api-key")
    }

    /// Read off the UI thread. Tests supply a fake reader without user credentials.
    ///
    /// Returns:
    ///   The saved key, or nil when no key exists. A cancelled caller never receives a key.
    static func readAsync(using reader: @escaping @Sendable () throws -> String? = { try KeyStore.read() }) async throws -> String? {
        try Task.checkCancellation()
        let value: String? = try await withCheckedThrowingContinuation { continuation in
            readQueue.async {
                do { continuation.resume(returning: try reader()) }
                catch { continuation.resume(throwing: error) }
            }
        }
        try Task.checkCancellation()
        return value
    }

    /// Read the local UTF-8 key. A supplied file URL is used only for isolated tests.
    static func read(file: URL? = nil) throws -> String? {
        let data: Data
        do { data = try Data(contentsOf: file ?? applicationFile) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile { return nil }
        guard let key = String(data: data, encoding: .utf8) else {
            throw AppError.message("本地密钥文件不是有效 UTF-8，请在 AI 设置中重新保存密钥。")
        }
        return key
    }

    /// Replace a nonempty key from a validated configuration, then bind its service.
    ///
    /// Clear the old binding before any write can change credential bytes. A reported
    /// write failure leaves the key unbound, even if the writer already replaced it.
    /// This is not an atomic transaction across the file and UserDefaults, and it
    /// does not provide a crash or power-loss guarantee. Tests inject both stores.
    static func saveBound(_ key: String, origin: String?, defaults: UserDefaults = .standard,
                          writer: (String) throws -> Void = { try save($0) }) throws {
        defaults.removeObject(forKey: "ai.keyOrigin")
        try writer(key)
        defaults.set(origin, forKey: "ai.keyOrigin")
    }

    /// Atomically replace the key inside a mode-0700 directory, or delete it for an empty save.
    static func save(_ key: String, file: URL? = nil) throws {
        let destination = file ?? applicationFile
        let manager = FileManager.default
        if key.isEmpty {
            do { try manager.removeItem(at: destination) }
            catch let error as CocoaError where error.code == .fileNoSuchFile { return }
            return
        }
        let directory = destination.deletingLastPathComponent()
        try manager.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        // Restrict an existing directory before an atomic write creates its temporary file.
        try manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
        try Data(key.utf8).write(to: destination, options: .atomic)
        try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: destination.path)
    }
}

struct SavedAnalysis: Codable, Identifiable {
    let id: UUID
    let createdAt: Date
    let source: String
    let analysis: Analysis
}

/// Store only user-saved results. A corrupt file is left intact and blocks writes.
final class NotebookStore {
    private(set) var entries: [SavedAnalysis] = []
    private(set) var loadError: String?
    private let file: URL
    /// Exports must stay outside this directory to protect runtime data and its lock.
    var storageDirectory: URL { file.deletingLastPathComponent() }
    /// Exact bytes last loaded or written by this instance; nil means the file was absent.
    private var persistedData: Data?
    /// Only a validated disk read can establish this, never an in-memory edit.
    private var hasValidatedSnapshot = false

    init(file: URL) {
        self.file = file
        reload()
    }

    /// Read disk state without writing. Keep the last readable list on failure.
    ///
    /// A successful read publishes the disk snapshot and clears loadError. A failed
    /// read keeps entries and the prior snapshot, sets loadError, and blocks writes
    /// until a successful reload. A missing file is a successful empty snapshot.
    func reload() {
        do {
            let data = try readPersistedData()
            if hasValidatedSnapshot && data == persistedData {
                // This also recovers from a failed read followed by an exact repair.
                loadError = nil
                return
            }
            let loaded = try data.map { try JSONDecoder().decode([SavedAnalysis].self, from: $0) } ?? []
            // UUID-based selection and deletion require one distinct record per identity.
            guard Set(loaded.map(\.id)).count == loaded.count else {
                throw AppError.message("收藏记录标识重复。")
            }
            // Publish the list and its exact bytes only after the full decode succeeds.
            entries = loaded
            persistedData = data
            hasValidatedSnapshot = true
            loadError = nil
        } catch {
            let retained = entries.isEmpty ? "原文件已保留。" : "已保留上次可读列表，并暂停写入。"
            loadError = "收藏文件无法读取，" + retained + "请备份后检查：\(file.path)"
        }
    }

    static func applicationStore() -> NotebookStore {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SelectEnglish", isDirectory: true)
        return NotebookStore(file: directory.appendingPathComponent("notebook.json"))
    }

    /// Interactive saves compare exact text and every analysis field, independent of UUID/date.
    func contains(source: String, analysis: Analysis) throws -> Bool {
        if let loadError { throw AppError.message(loadError) }
        let target = try NotebookImport.fingerprint(analysis)
        for entry in entries where entry.source.utf8.elementsEqual(source.utf8) {
            if try NotebookImport.fingerprint(entry.analysis) == target { return true }
        }
        return false
    }

    /// Return false without rewriting history when the exact result is already saved.
    @discardableResult
    func save(source: String, analysis: Analysis) throws -> Bool {
        if try contains(source: source, analysis: analysis) {
            try verifyDiskSnapshot()
            return false
        }
        var updated = entries
        updated.insert(SavedAnalysis(id: UUID(), createdAt: Date(), source: source, analysis: analysis), at: 0)
        try persist(updated)
        return true
    }

    func delete(confirmed entry: SavedAnalysis, selectedID: UUID?) throws {
        guard selectedID == entry.id, let current = entries.first(where: { $0.id == entry.id }),
              try NotebookImport.fingerprint(current) == NotebookImport.fingerprint(entry) else {
            throw AppError.message("选中的收藏已改变，请重新选择后再删除。")
        }
        try delete(id: entry.id)
    }

    func delete(id: UUID) throws {
        try persist(entries.filter { $0.id != id })
    }

    /// Apply the exact read-only preview once. Existing records are never replaced.
    /// Call with the same main-thread ownership as save/delete; commit before publication.
    func applyImport(_ plan: NotebookImport.Plan) throws -> Int {
        if let loadError { throw AppError.message(loadError) }
        guard try plan.matchesExisting(entries) else { throw NotebookImport.Failure.stalePreview }
        guard !plan.additions.isEmpty else { return 0 }
        try persist(entries + plan.additions)
        return plan.additions.count
    }

    /// Read the current file, treating only a missing file as an empty notebook.
    private func readPersistedData() throws -> Data? {
        do { return try Data(contentsOf: file) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile { return nil }
    }

    private func verifyDiskSnapshot() throws {
        guard try readPersistedData() == persistedData else {
            throw AppError.message("收藏文件已被其他程序修改，未覆盖文件。请在“我的收藏”中点击“重新读取收藏”后重试。")
        }
    }

    private func persist(_ updated: [SavedAnalysis]) throws {
        if let loadError { throw AppError.message(loadError) }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Atomic data replacement changes its inode. Keep a separate lock file and never unlink it.
        let descriptor = open(file.appendingPathExtension("lock").path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
        defer { close(descriptor) }
        // Reject contention instead of waiting for another instance on the UI save path.
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            let code = errno
            if code == EWOULDBLOCK {
                throw AppError.message("收藏正在被其他实例写入，未修改文件。请稍后在“我的收藏”中重新读取后重试。")
            }
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(code))
        }
        // Refuse observed external changes instead of replacing favorites from a stale snapshot.
        // The sidecar lock covers cooperating instances only, not arbitrary external programs.
        try verifyDiskSnapshot()
        let data = try JSONEncoder().encode(updated)
        try data.write(to: file, options: [.atomic, .completeFileProtectionUnlessOpen])
        persistedData = data
        hasValidatedSnapshot = false
        entries = updated
    }
}
