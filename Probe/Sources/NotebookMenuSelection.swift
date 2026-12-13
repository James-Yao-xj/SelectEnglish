import AppKit

/// Bind notebook menu items to record identity so prepending records cannot change their target.
enum NotebookMenuSelection {
    static let maximumPreviewScalars = 1_024

    /// Compact one display label without normalizing or modifying the saved source.
    /// Bound the display copy first: a single grapheme can contain thousands of scalars.
    /// This is presentation only, not the selection UTF16 limit.
    static func previewTitle(for entry: SavedAnalysis, dateLabel: String) -> String {
        let bounded = String(entry.source.unicodeScalars.prefix(maximumPreviewScalars))
        let preview = String(bounded.prefix(55)).collapsingWhitespace()
        return preview.isEmpty ? dateLabel : dateLabel + " · " + preview
    }

    static func item(for entry: SavedAnalysis, title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.representedObject = entry.id
        return item
    }

    /// A picker position is only a hint. The unique UUID remains authoritative after refreshes.
    static func entry(for item: NSMenuItem?, in entries: [SavedAnalysis], indexHint: Int? = nil) -> SavedAnalysis? {
        guard let id = item?.representedObject as? UUID else { return nil }
        if let indexHint, entries.indices.contains(indexHint), entries[indexHint].id == id {
            return entries[indexHint]
        }
        return entries.first { $0.id == id }
    }
}
