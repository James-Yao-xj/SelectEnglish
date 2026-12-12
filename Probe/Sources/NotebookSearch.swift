import Foundation

/// Search and arrange saved content without changing stored records.
enum NotebookSearch {
    enum Order: Int, CaseIterable {
        case savedOrder, newestFirst, oldestFirst
        var title: String {
            switch self {
            case .savedOrder: return "保存顺序"
            case .newestFirst: return "时间：新到旧"
            case .oldestFirst: return "时间：旧到新"
            }
        }
    }

    /// Change display order only. Equal dates keep their original input positions.
    static func ordered(_ entries: [SavedAnalysis], by order: Order) -> [SavedAnalysis] {
        guard order != .savedOrder else { return entries }
        return entries.enumerated().sorted { left, right in
            if left.element.createdAt == right.element.createdAt { return left.offset < right.offset }
            return order == .newestFirst
                ? left.element.createdAt > right.element.createdAt
                : left.element.createdAt < right.element.createdAt
        }.map(\.element)
    }

    /// Return records that contain the trimmed query in one original learning field.
    ///
    /// Matching ignores case and canonical Unicode form, but preserves accents and
    /// punctuation. A blank query returns all records. No files or services are used.
    static func results(in entries: [SavedAnalysis], query: String) -> [SavedAnalysis] {
        results(in: entries, query: query, shouldContinue: { true })
    }

    /// Stop between records and return no partial results when cancelled.
    /// A Foundation match already in progress cannot be interrupted.
    static func results(in entries: [SavedAnalysis], query: String, shouldContinue: () -> Bool) -> [SavedAnalysis] {
        guard shouldContinue() else { return [] }
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
            .precomposedStringWithCanonicalMapping
        guard !term.isEmpty else { return shouldContinue() ? entries : [] }
        var results: [SavedAnalysis] = []
        for entry in entries {
            guard shouldContinue() else { return [] }
            let analysis = entry.analysis
            var fields = [entry.source, analysis.translation]
            if let explanation = analysis.sentenceExplanation { fields.append(explanation) }
            for word in analysis.vocabulary ?? [] {
                fields.append(contentsOf: [word.word, word.partOfSpeech, word.meaning])
            }
            for expression in analysis.expressions {
                fields.append(contentsOf: [expression.phrase, expression.meaning, expression.usage, expression.example])
            }
            if fields.contains(where: {
                $0.precomposedStringWithCanonicalMapping.range(of: term, options: [.caseInsensitive, .literal]) != nil
            }) { results.append(entry) }
        }
        return shouldContinue() ? results : []
    }
}
