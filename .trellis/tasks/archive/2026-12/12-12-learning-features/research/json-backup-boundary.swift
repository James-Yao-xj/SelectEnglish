import Foundation

// Synthetic protocol-boundary probe. No native UI, user files or provider calls.
@main struct JSONBackupBoundaryProbe {
    static func main() throws {
        let id = UUID(), date = Date(timeIntervalSince1970: 123)
        let analysis = Analysis(translation: "Synthetic", expressions: [])
        let empty = SavedAnalysis(id: id, createdAt: date, source: "", analysis: analysis)
        let overhead = try JSONEncoder().encode([empty]).count
        let record = SavedAnalysis(id: id, createdAt: date,
            source: String(repeating: "x", count: NotebookImport.maximumBytes - overhead), analysis: analysis)
        let compact = try JSONEncoder().encode([record])
        let accepted = try NotebookImport.decode(compact).count
        print("synthetic input bytes=\(compact.count), accepted records=\(accepted)")
        do {
            let bytes = try NotebookExport.data(for: [record], format: .jsonBackup)
            let result: String
            do { _ = try NotebookImport.decode(bytes); result = "accepted" }
            catch let failure as NotebookImport.Failure { result = String(describing: failure) }
            print("synthetic JSON bytes=\(bytes.count), import limit=\(NotebookImport.maximumBytes), import=\(result)")
        } catch is AppError {
            print("export rejected before producing a backup above import bound")
        }
    }
}
