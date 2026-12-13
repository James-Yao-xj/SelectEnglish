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
    static func ordered(_ entries: [SavedAnalysis], by order: Order,
                        shouldContinue: () -> Bool = { true }) -> [SavedAnalysis] {
        guard order != .savedOrder else { return shouldContinue() ? entries : [] }
        // A filter preserves order. A chronological result can already be in the requested order.
        // Poll every 1024 positions or 4096 comparisons without locking for each item.
        let newest = order == .newestFirst
        var i = 1
        while i < entries.count {
            if i & 1023 == 0 && !shouldContinue() { return [] }
            let previous = entries[i - 1].createdAt, current = entries[i].createdAt
            if newest ? previous < current : previous > current { break }
            i += 1
        }
        guard i < entries.count else { return shouldContinue() ? entries : [] }
        do {
            var keys = try entries.indices.map { index in
                if index & 1023 == 0 && !shouldContinue() { throw CancellationError() }
                return (index: index, date: entries[index].createdAt)
            }
            var comparisons = 0
            try keys.sort { left, right in
                comparisons &+= 1
                if comparisons & 4095 == 0 && !shouldContinue() { throw CancellationError() }
                if left.date == right.date { return left.index < right.index }
                return newest ? left.date > right.date : left.date < right.date
            }
            let result = try keys.indices.map { offset in
                if offset & 1023 == 0 && !shouldContinue() { throw CancellationError() }
                return entries[keys[offset].index]
            }
            return shouldContinue() ? result : []
        } catch { return [] }
    }

    /// Return records that contain the trimmed query in one original learning field.
    ///
    /// Matching ignores case and canonical Unicode form, but preserves accents and
    /// punctuation. A blank query returns all records. No files or services are used.
    static func results(in entries: [SavedAnalysis], query: String) -> [SavedAnalysis] {
        results(in: entries, query: query, shouldContinue: { true })
    }

    /// Stop between records and within large historical lists without returning partial results.
    /// A Foundation match already in progress cannot be interrupted.
    static func results(in entries: [SavedAnalysis], query: String, shouldContinue: () -> Bool) -> [SavedAnalysis] {
        guard shouldContinue() else { return [] }
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
            .precomposedStringWithCanonicalMapping
        guard !term.isEmpty else { return shouldContinue() ? entries : [] }
        func matches(_ field: String) -> Bool {
            field.precomposedStringWithCanonicalMapping.range(of: term, options: [.caseInsensitive, .literal]) != nil
        }

        // A single imported record can have many thousands of words or expressions.
        var results: [SavedAnalysis] = []
        entryLoop: for entry in entries {
            guard shouldContinue() else { return [] }
            let analysis = entry.analysis
            if matches(entry.source) || matches(analysis.translation) || analysis.sentenceExplanation.map(matches) == true {
                results.append(entry)
                continue
            }
            let words = analysis.vocabulary ?? []
            for index in words.indices {
                if index > 0 && index.isMultiple(of: 64) && !shouldContinue() { return [] }
                let word = words[index]
                if matches(word.word) || matches(word.partOfSpeech) || matches(word.meaning) {
                    results.append(entry)
                    continue entryLoop
                }
            }
            for index in analysis.expressions.indices {
                if index > 0 && index.isMultiple(of: 64) && !shouldContinue() { return [] }
                let expression = analysis.expressions[index]
                if matches(expression.phrase) || matches(expression.meaning)
                    || matches(expression.usage) || matches(expression.example) {
                    results.append(entry)
                    continue entryLoop
                }
            }
        }
        return shouldContinue() ? results : []
    }
}
