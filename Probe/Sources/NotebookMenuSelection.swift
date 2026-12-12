import AppKit

/// Bind notebook menu items to record identity so prepending records cannot change their target.
enum NotebookMenuSelection {
    static let maximumPreviewScalars = 1_024

    /// Compact one display label without normalizing or modifying the saved source.
    /// Bound the display copy first: a single grapheme can contain thousands of scalars.
    /// This is presentation only, not the selection UTF16 limit.
    static func previewTitle(for entry: SavedAnalysis, dateLabel: String) -> String {
        let bounded = String(String.UnicodeScalarView(entry.source.unicodeScalars.prefix(maximumPreviewScalars)))
        let preview = bounded.prefix(55).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return preview.isEmpty ? dateLabel : dateLabel + " · " + preview
    }

    static func item(for entry: SavedAnalysis, title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.representedObject = entry.id
        return item
    }

    /// Resolve the selected record by UUID, never by its current array position or display title.
    static func entry(for item: NSMenuItem?, in entries: [SavedAnalysis]) -> SavedAnalysis? {
        guard let id = item?.representedObject as? UUID else { return nil }
        return entries.first { $0.id == id }
    }
}
