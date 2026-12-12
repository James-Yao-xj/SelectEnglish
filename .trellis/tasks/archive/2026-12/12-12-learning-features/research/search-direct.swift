// Research only: direct NSString changes Unicode matching; ASCII fast path gave little benefit. Do not ship these variants.
import Foundation

/// Search saved content without changing record identity, order, or stored text.
enum DirectNotebookSearch {
    /// Return records that contain the trimmed query in one original learning field.
    ///
    /// Matching ignores case and canonical Unicode form, but preserves accents and
    /// punctuation. A blank query returns all records. No files or services are used.
    static func results(in entries: [SavedAnalysis], query: String) -> [SavedAnalysis] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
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
                ($0.precomposedStringWithCanonicalMapping as NSString).range(of: term, options: [.caseInsensitive, .literal]).location != NSNotFound
            }
        }
    }
}

import Foundation

/// Search saved content without changing record identity, order, or stored text.
enum ASCIINotebookSearch {
    /// Return records that contain the trimmed query in one original learning field.
    ///
    /// Matching ignores case and canonical Unicode form, but preserves accents and
    /// punctuation. A blank query returns all records. No files or services are used.
    static func results(in entries: [SavedAnalysis], query: String) -> [SavedAnalysis] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
            .precomposedStringWithCanonicalMapping
        guard !term.isEmpty else { return entries }
        let asciiTerm = term.utf8.allSatisfy { $0 < 128 } ? term.lowercased() : nil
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
                let field = $0.precomposedStringWithCanonicalMapping
                if let asciiTerm, field.utf8.allSatisfy({ $0 < 128 }) {
                    return field.lowercased().contains(asciiTerm)
                }
                return field.range(of: term, options: [.caseInsensitive, .literal]) != nil
            }
        }
    }
}

@main struct CompareSearch {
    static func main() {
        let fragments = ["café", "cafe\u{301}", "Straße", "STRASSE", "İstanbul", "istanbul", "I\u{307}", "\u{301}", "👩‍💻", "A😀é", "क्‍ष", "日本語", "σςΣ", "ǅ", "ﬀ", "abc.def", "word\nline", "é\u{323}", "e\u{323}\u{301}", "ＡＢＣ", "\u{200d}", "\u{fe0f}", "a\r\nb", "a\0b"]
        let samples = fragments.enumerated().map { index, text in
            SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: Double(index)), source: text,
                analysis: Analysis(translation: "", expressions: []))
        }
        var comparisons = 0
        for query in fragments + ["e", "é", "ss", "i", "I", "👩", "💻", "😀", "a", "A", ".", " "] {
            let expected = NotebookSearch.results(in: samples, query: query).map(\.id)
            let direct = DirectNotebookSearch.results(in: samples, query: query).map(\.id)
            if expected != direct { print("NSString mismatch queryScalars=\(query.unicodeScalars.map { $0.value }) expectedCount=\(expected.count) directCount=\(direct.count) expectedSources=\(samples.filter { expected.contains($0.id) }.map { $0.source.unicodeScalars.map { $0.value } }) directSources=\(samples.filter { direct.contains($0.id) }.map { $0.source.unicodeScalars.map { $0.value } })") }
            precondition(expected == ASCIINotebookSearch.results(in: samples, query: query).map(\.id), "ASCII fast path changes matching semantics")
            comparisons += samples.count
        }
        print("Unicode comparisons passed: \(comparisons)")
        if CommandLine.arguments.contains("--unicode-only") { return }
        let analysis = Analysis(translation: "学习例句中的已有中文释义。", expressions: [.init(phrase: "in stride", meaning: "从容应对", usage: "已有用法说明。", example: "She took the change in stride.")], vocabulary: [.init(word: "learning", partOfSpeech: "noun", meaning: "学习"), .init(word: "café", partOfSpeech: "noun", meaning: "咖啡馆")], sentenceExplanation: "已有句意解析。")
        let entries = (0..<5000).map { index in
            SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: Double(index)), source: "Synthetic learning record \(index). " + String(repeating: "A cafe\u{301} offers a calm place to read and learn. ", count: 8), analysis: analysis)
        }
        for iteration in 1...3 {
            for query in ["learning", "CAFÉ", "absent-query"] {
                for (name, operation) in [("Swift", NotebookSearch.results), ("NSString", DirectNotebookSearch.results), ("ASCII", ASCIINotebookSearch.results)] {
                    let start = DispatchTime.now().uptimeNanoseconds
                    let matches = operation(entries, query)
                    let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
                    print("run=\(iteration) variant=\(name) query=\(query) matches=\(matches.count) ms=\(String(format: "%.2f", elapsed))")
                }
            }
        }
    }
}
