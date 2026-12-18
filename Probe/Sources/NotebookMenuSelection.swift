import Foundation

/// Keep list captions separate from the stable identity used by notebook actions.
enum NotebookMenuSelection {
    static let maximumPreviewScalars = 1_024

    /// Compact one display label without normalizing or modifying the saved source.
    /// Bound the display copy first: a single grapheme can contain thousands of scalars.
    /// This is presentation only, not the selection UTF16 limit.
    static func preview(_ text: String) -> String {
        let bounded = String(text.unicodeScalars.prefix(maximumPreviewScalars))
        return String(bounded.prefix(55)).collapsingWhitespace()
    }

    /// A row is only a hint. Reloading a snapshot must resolve the original UUID again.
    static func entry(for id: UUID?, in entries: [SavedAnalysis], indexHint: Int? = nil) -> SavedAnalysis? {
        guard let id else { return nil }
        if let indexHint, entries.indices.contains(indexHint), entries[indexHint].id == id {
            return entries[indexHint]
        }
        return entries.first { $0.id == id }
    }
}
