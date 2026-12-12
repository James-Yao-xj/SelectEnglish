// Research only: this candidate fails the dotted-I partial-grapheme expectation. Do not ship this variant.
import Foundation

/// Search saved content without changing record identity, order, or stored text.
enum FoldedNotebookSearch {
    /// Return records that contain the trimmed query in one original learning field.
    ///
    /// Matching ignores case and canonical Unicode form, but preserves accents and
    /// punctuation. A blank query returns all records. No files or services are used.
    static func results(in entries: [SavedAnalysis], query: String) -> [SavedAnalysis] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
             .folding(options: .caseInsensitive, locale: Locale(identifier: "en_US_POSIX"))
            .precomposedStringWithCanonicalMapping
        guard !term.isEmpty else { return entries }
        return entries.filter { entry in
            let analysis = entry.analysis
            var fields = [entry.source, analysis.translation]
            if let explanation = analysis.sentenceExplanation { fields.append(explanation) }
            for word in analysis.vocabulary ?? [] {
                fields.append(contentsOf: [word.word, word.partOfSpeech, word.meaning])
            }
            for expression in analysis.expressions {
                fields.append(contentsOf: [expression.phrase, expression.meaning, expression.usage, expression.example])
            }
            return fields.contains {
                $0.folding(options: .caseInsensitive, locale: Locale(identifier: "en_US_POSIX")).precomposedStringWithCanonicalMapping.range(of: term, options: [.literal]) != nil
            }
        }
    }
}

@main struct FoldSearchChecks {
    static func main() {
        let sources = ["ofer", "offer", "oﬀer", "OFFER", "café", "cafe\u{301}", "ff", "f", "ﬀ", "Straße", "STRASSE", "i", "İ", "I\u{307}"]
        let entries = sources.enumerated().map { index, source in SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: Double(index)), source: source, analysis: Analysis(translation: "", expressions: [])) }
        var failures = 0
        for (query, expected) in [("oﬀer", [1, 2, 3]), ("ﬀ", [1, 2, 3, 6, 8]), ("CAFÉ", [4, 5]), ("strasse", [9, 10]), ("İ", [12, 13]), ("i", [11])] {
            let old = NotebookSearch.results(in: entries, query: query).map(\.id)
            let proposed = FoldedNotebookSearch.results(in: entries, query: query).map(\.id)
            let wanted = expected.map { entries[$0].id }
            print("queryScalars=\(query.unicodeScalars.map { $0.value }) baselineIndices=\(entries.indices.filter { old.contains(entries[$0].id) }) proposedIndices=\(entries.indices.filter { proposed.contains(entries[$0].id) }) expectedIndices=\(expected)")
            if proposed != wanted { failures += 1 }
        }
        print("Failed expectations: \(failures)")
        if failures > 0 { exit(1) }
    }
}
