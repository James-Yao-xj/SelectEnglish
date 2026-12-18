import Foundation

/// Expose only selection and scoped hierarchy operations to the extraction algorithm.
protocol SelectionAccess {
    associatedtype Node: Hashable
    associatedtype Marker
    func text(_ node: Node, attribute: String) -> String?
    func parent(_ node: Node) -> Node?
    func children(_ node: Node, limit: Int) -> [Node]
    func selectedRange(_ node: Node) -> NSRange?
    func selectedRanges(_ node: Node) -> [NSRange]?
    func attributedText(_ node: Node, range: NSRange) -> String?
    func attributedText(_ node: Node, marker: Marker) -> String?
    func string(_ node: Node, range: NSRange) -> String?
    func selectedMarker(_ node: Node) -> Marker?
    func length(_ node: Node, marker: Marker) -> Int?
    func string(_ node: Node, marker: Marker) -> String?
}

/// Extract actual selected text without reading document values or unrelated window siblings.
struct SelectionExtraction<Access: SelectionAccess> {
    let access: Access
    let now: () -> TimeInterval
    let canContinue: () -> Bool
    var maximumCalls = 256
    var maximumNodes = 80
    var maximumDepth = 8
    var maximumSeconds: TimeInterval = 1.5

    struct Result {
        let text: String
        let role: String
        /// A container may expose only part of a selection. Confirm it before analysis.
        let requiresConfirmation: Bool
    }

    func read(focused: Access.Node) -> Result? {
        let deadline = now() + maximumSeconds
        var calls = 0
        func call<T>(_ operation: () -> T?) -> T? {
            guard calls < maximumCalls, now() < deadline, canContinue() else { return nil }
            calls += 1
            let value = operation()
            return canContinue() && now() < deadline ? value : nil
        }
        func usable(_ text: String?, length: Int) -> String? {
            guard let text, text.utf16.count == length,
                  text.rangeOfCharacter(from: .whitespacesAndNewlines.inverted) != nil else { return nil }
            return text
        }
        func selected(_ node: Access.Node, allowRangeList: Bool = true) -> String? {
            if let text = call({ access.text(node, attribute: "AXSelectedText") }), !text.isEmpty {
                let length = text.utf16.count
                guard length <= SelectedTextLimit.maximumUTF16Units else { return nil }
                if text.rangeOfCharacter(from: .whitespacesAndNewlines.inverted) != nil { return text }
            }
            var selection = call { access.selectedRange(node) }
            if allowRangeList, selection == nil, let ranges = call({ access.selectedRanges(node) }), ranges.count == 1 {
                selection = ranges[0]
            }
            if let range = selection, range.location != NSNotFound, range.location >= 0,
               range.length > 0, range.length <= SelectedTextLimit.maximumUTF16Units, range.location <= Int.max - range.length {
                if let text = usable(call { access.string(node, range: range) }, length: range.length)
                    ?? usable(call { access.attributedText(node, range: range) }, length: range.length) {
                    return text
                }
            }
            if let marker = call({ access.selectedMarker(node) }),
               let length = call({ access.length(node, marker: marker) }), length > 0, length <= SelectedTextLimit.maximumUTF16Units {
                return usable(call { access.string(node, marker: marker) }, length: length)
                    ?? usable(call { access.attributedText(node, marker: marker) }, length: length)
            }
            return nil
        }
        func result(_ text: String, node: Access.Node, requiresConfirmation: Bool) -> Result? {
            let role = call({ access.text(node, attribute: "AXRole") }) ?? "未知"
            // Metadata calls share the deadline; a late result must not be published.
            guard canContinue(), now() < deadline else { return nil }
            return Result(text: text, role: role, requiresConfirmation: requiresConfirmation)
        }
        if let text = selected(focused) { return result(text, node: focused, requiresConfirmation: false) }

        // Only a proven PDF root may open descendant traversal. Never search a whole window.
        var ancestor: Access.Node? = focused
        var ancestors = Set<Access.Node>()
        var pdfRoot: Access.Node?
        // Only follow content nodes to their nearest selection owner. Never cross a form control or frame.
        var seekOwner = true
        for _ in 0..<7 {
            guard let node = ancestor, ancestors.insert(node).inserted else { break }
            let role = call({ access.text(node, attribute: "AXRole") })
            if role == "AXWindow" || role == "AXApplication" { break }
            let subrole = call({ access.text(node, attribute: "AXSubrole") })
            let url = call({ access.text(node, attribute: "AXURL") }).flatMap(URL.init(string:))
            let chromePDF = url?.scheme == "chrome-extension" && url?.host == "mhjfbmdgcfjbbpaeojofohoefgiehjai"
            if subrole == "AXPDFDocument" || url?.pathExtension.lowercased() == "pdf" || chromePDF {
                pdfRoot = node
                break
            }
            if seekOwner {
                if node != focused, ["AXWebArea", "AXTextArea", "AXDocument"].contains(role ?? "") {
                    if let text = selected(node) {
                        return result(text, node: node, requiresConfirmation: true)
                    }
                }
                seekOwner = ["AXStaticText", "AXLink", "AXGroup", "AXHeading", "AXParagraph", "AXImage"].contains(role ?? "")
            }
            ancestor = call({ access.parent(node) })
        }
        guard let pdfRoot else { return nil }
        var queue: [(Access.Node, Int)] = [(pdfRoot, 0)]
        var visited = Set<Access.Node>()
        var index = 0
        while index < queue.count, visited.count < maximumNodes, calls < maximumCalls, now() < deadline, canContinue() {
            let (node, depth) = queue[index]
            index += 1
            guard visited.insert(node).inserted else { continue }
            let role = call({ access.text(node, attribute: "AXRole") })
            if ["AXWindow", "AXApplication", "AXToolbar", "AXTextField", "AXTextArea", "AXComboBox",
                "AXSecureTextField", "AXButton", "AXPopUpButton", "AXSlider"].contains(role ?? "") { continue }
            // Preserve the PDF walk budget on nodes without a primary range.
            if node != focused, let text = selected(node, allowRangeList: false) {
                // Bounded discovery cannot prove that a descendant contains the full selection.
                return result(text, node: node, requiresConfirmation: true)
            }
            guard depth < maximumDepth else { continue }
            let remaining = maximumNodes - visited.count - (queue.count - index)
            guard remaining > 0 else { continue }
            let children = call({ access.children(node, limit: remaining) }) ?? []
            queue.append(contentsOf: children.prefix(remaining).map { ($0, depth + 1) })
        }
        return nil
    }
}
