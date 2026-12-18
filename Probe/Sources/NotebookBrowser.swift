import AppKit

/// A scrollable snapshot of the published results. Reloads never publish an intermediate selection.
final class NotebookBrowser: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    private let table = NSTableView()
    private var entries: [SavedAnalysis] = []
    private var publishing = false
    var onSelection: (() -> Void)?
    private let date: DateFormatter = {
        let format = DateFormatter()
        format.dateStyle = .medium
        format.timeStyle = .short
        return format
    }()

    func makeList() -> NSScrollView {
        let list = NSScrollView()
        list.hasVerticalScroller = true
        list.borderType = .bezelBorder
        table.headerView = nil
        table.style = .inset
        table.rowHeight = 76
        table.intercellSpacing = NSSize(width: 0, height: 4)
        table.allowsMultipleSelection = false
        table.allowsEmptySelection = false
        table.setAccessibilityLabel("收藏列表，使用上下方向键切换记录")
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("favorite"))
        column.title = "收藏"
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        table.dataSource = self
        table.delegate = self
        list.documentView = table
        return list
    }

    private var selectedID: UUID?
    var selected: SavedAnalysis? {
        NotebookMenuSelection.entry(for: selectedID, in: entries, indexHint: table.selectedRow)
    }

    var neighborID: UUID? {
        let row = table.selectedRow
        guard entries.indices.contains(row), entries[row].id == selectedID else { return nil }
        if row + 1 < entries.count { return entries[row + 1].id }
        return row > 0 ? entries[row - 1].id : nil
    }

    private func rememberSelection() {
        let row = table.selectedRow
        selectedID = entries.indices.contains(row) ? entries[row].id : nil
    }

    func publish(_ snapshot: [SavedAnalysis], preferred: UUID?) {
        publishing = true
        defer { publishing = false }
        selectedID = nil
        entries = snapshot
        table.reloadData()
        table.isEnabled = !entries.isEmpty
        guard !entries.isEmpty else { return }
        let row = preferred.flatMap { id in entries.firstIndex { $0.id == id } } ?? 0
        table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        rememberSelection()
        table.scrollRowToVisible(row)
    }

    func numberOfRows(in tableView: NSTableView) -> Int { entries.count }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard !publishing else { return }
        rememberSelection()
        onSelection?()
    }

    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        guard entries.indices.contains(row), let column else { return nil }
        let cell = tableView.makeView(withIdentifier: column.identifier, owner: nil) as? FavoriteCell ?? FavoriteCell()
        cell.identifier = column.identifier
        let entry = entries[row]
        cell.configure(entry, date: date.string(from: entry.createdAt))
        return cell
    }

    static func detail(_ entry: SavedAnalysis) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let sections = [(heading: "原文", text: entry.source)] + entry.analysis.displaySections
        let accents: [NSColor] = [.systemBlue, .systemPurple, .systemTeal, .systemOrange]
        for (index, section) in sections.enumerated() {
            let color = accents[index % accents.count]
            let accent = NSColor(name: nil) { appearance in
                let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                return color.blended(withFraction: dark ? 0.32 : 0.30, of: dark ? .white : .black) ?? color
            }
            let heading = NSMutableParagraphStyle()
            heading.paragraphSpacingBefore = index == 0 ? 0 : 22
            heading.paragraphSpacing = 8
            result.append(NSAttributedString(string: "▎ " + section.heading + "\n", attributes: [
                .font: NSFont.systemFont(ofSize: 14, weight: .bold), .foregroundColor: accent,
                .paragraphStyle: heading
            ]))
            let body = NSMutableParagraphStyle()
            body.lineSpacing = 5
            body.paragraphSpacing = 3
            result.append(NSAttributedString(string: section.text + (index == sections.count - 1 ? "" : "\n"), attributes: [
                .font: NSFont.systemFont(ofSize: index == 0 ? 19 : 15, weight: index == 0 ? .medium : .regular),
                .foregroundColor: NSColor.labelColor, .paragraphStyle: body
            ]))
        }
        return result
    }
}

private final class FavoriteCell: NSTableCellView {
    private let source = NSTextField(labelWithString: "")
    private let translation = NSTextField(labelWithString: "")
    private let metadata = NSTextField(labelWithString: "")

    init() {
        super.init(frame: .zero)
        source.font = .systemFont(ofSize: 14, weight: .semibold)
        translation.font = .systemFont(ofSize: 13)
        metadata.font = .systemFont(ofSize: 11)
        let labels = [source, translation, metadata]
        let stack = NSStackView(views: labels)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        for label in labels {
            label.lineBreakMode = .byTruncatingTail
            label.maximumNumberOfLines = 1
            label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            label.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
        updateColors()
    }

    required init?(coder: NSCoder) { fatalError("Programmatic cell") }

    override var backgroundStyle: NSView.BackgroundStyle {
        didSet { updateColors() }
    }

    private func updateColors() {
        let highlighted = backgroundStyle == .emphasized
        source.textColor = highlighted ? .alternateSelectedControlTextColor : .labelColor
        translation.textColor = highlighted ? .alternateSelectedControlTextColor : .secondaryLabelColor
        metadata.textColor = translation.textColor
    }

    func configure(_ entry: SavedAnalysis, date: String) {
        let title = NotebookMenuSelection.preview(entry.source)
        source.stringValue = title.isEmpty ? "未命名收藏" : title
        translation.stringValue = NotebookMenuSelection.preview(entry.analysis.translation)
        metadata.stringValue = date
        setAccessibilityLabel([source.stringValue, translation.stringValue, date].joined(separator: "，"))
    }
}
