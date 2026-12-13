import Foundation
import AppKit

func check(_ condition: @autoclosure () -> Bool, _ message: String) throws {
    if !condition() { throw AppError.message("TEST FAILED: \(message)") }
}

@main struct NotebookSearchChecks {
    static func main() throws {
        let modern = SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 123),
            source: "A cafe\u{301} called C++.", analysis: Analysis(
                translation: "一家咖啡馆", expressions: [.init(phrase: "called C++", meaning: "名叫", usage: "命名用法", example: "They called it home.")],
                vocabulary: [.init(word: "café", partOfSpeech: "noun", meaning: "饮品店")], sentenceExplanation: "过去分词作定语"))
        let legacy = SavedAnalysis(id: UUID(), createdAt: modern.createdAt, source: "A different original.",
            analysis: Analysis(translation: "旧收藏译文", expressions: []))
        let entries = [legacy, modern]
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let bytes = try encoder.encode(entries)
        for query in ["", " \n\t\u{2003}"] {
            try check(NotebookSearch.results(in: entries, query: query).map(\.id) == entries.map(\.id), "blank query preserves all IDs and order")
        }
        for query in [" CAFÉ ", "cafe\u{301}", "C++", "咖啡馆", "noun", "饮品店", "名叫", "命名用法", "called it home", "过去分词"] {
            try check(NotebookSearch.results(in: entries, query: query).map(\.id) == [modern.id], "search original and each learning field: \(query)")
        }
        for query in ["missing", "cafe", "C.*", "没有选出", "生词", "A different original.旧收藏译文"] {
            try check(NotebookSearch.results(in: entries, query: query).isEmpty, "literal search excludes accents, generated labels and cross-field joins")
        }
        try check(NotebookSearch.results(in: entries, query: "旧收藏").map(\.id) == [legacy.id], "legacy optional fields stay searchable")
        try check(NotebookSearch.results(in: entries, query: "original").map(\.id) == [legacy.id], "source search works without live validation")
        try check(NotebookSearch.results(in: [], query: "word").isEmpty, "empty collection has no matches")
        // Make each later field searchable even when its term is absent from the source.
        let nested = SavedAnalysis(id: UUID(), createdAt: modern.createdAt, source: "A different original.",
            analysis: Analysis(translation: "旧收藏译文", expressions: [
                .init(phrase: "first", meaning: "甲", usage: "乙", example: "丙"),
                .init(phrase: "turn up", meaning: "出现了", usage: "非正式", example: "They arrived late.")
            ], vocabulary: [
                .init(word: "first", partOfSpeech: "adjective", meaning: "最初"),
                .init(word: "reappear", partOfSpeech: "verb", meaning: "再次出现")
            ]))
        let history = [legacy, nested, modern]
        for query in ["REAPPEAR", "verb", "再次出现", "TURN UP", "出现了", "非正式", "arrived late", "出现"] {
            try check(NotebookSearch.results(in: history, query: query).map(\.id) == [nested.id],
                "later saved fields match independently and repeated matches include the record once")
        }
        try check(NotebookSearch.results(in: history, query: "最初reappear").isEmpty
            && NotebookSearch.results(in: history, query: "丙turn up").isEmpty,
            "matches cannot span adjacent words or expressions")
        let afterRecords = try encoder.encode(entries)
        try check(afterRecords == bytes, "search preserves raw records")
        let returned = NotebookSearch.results(in: entries, query: "CAFÉ")[0]
        try check(Array(returned.source.utf8) == Array(modern.source.utf8), "search returns original decomposed source bytes")

        let mixed = [30.25, 10.125, 20.5, 10.125].enumerated().map { index, time in
            SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: time),
                source: "cafe\u{301} \(index) 😀", analysis: legacy.analysis)
        }
        let saved = try encoder.encode(mixed)
        try check(NotebookSearch.ordered(mixed, by: .savedOrder).map(\.id) == mixed.map(\.id), "default order preserves imported mixed chronology")
        let newest = NotebookSearch.ordered(mixed, by: .newestFirst)
        let oldest = NotebookSearch.ordered(mixed, by: .oldestFirst)
        try check(newest.map(\.id) == [mixed[0], mixed[2], mixed[1], mixed[3]].map(\.id)
            && oldest.map(\.id) == [mixed[1], mixed[3], mixed[2], mixed[0]].map(\.id), "date order is explicit and ties retain original position in both directions")
        for entry in newest + oldest {
            let originalEntry = mixed.first { $0.id == entry.id }!
            let originalBytes = try encoder.encode(originalEntry)
            let reorderedBytes = try encoder.encode(entry)
            try check(originalBytes == reorderedBytes, "sorting preserves exact UUID/date/raw Unicode/history fields")
        }
        let mixedAfter = try encoder.encode(mixed)
        // Repeated identifiers cannot stand in for input positions when dates tie.
        let tied = (0..<200).map { index in
            SavedAnalysis(id: legacy.id, createdAt: Date(timeIntervalSince1970: Double(index % 2)),
                source: "cafe\u{301} \(index)", analysis: legacy.analysis)
        }
        for direction in [NotebookSearch.Order.oldestFirst, .newestFirst] {
            let expected = (direction == .oldestFirst ? [0, 1] : [1, 0]).flatMap { parity in
                stride(from: parity, to: tied.count, by: 2).map { Data(tied[$0].source.utf8) }
            }
            let actual = NotebookSearch.ordered(tied, by: direction).map { Data($0.source.utf8) }
            try check(actual == expected, "chronology preserves every original position across long tied runs")
        }
        try check(mixedAfter == saved && NotebookSearch.ordered([], by: .newestFirst).isEmpty,
            "ordering neither mutates input nor fabricates empty records")
        let filteredOrder = NotebookSearch.ordered(NotebookSearch.results(in: mixed, query: "CAFÉ"), by: .oldestFirst)
        try check(filteredOrder.map(\.id) == oldest.map(\.id), "explicit sort composes with unchanged canonical matching")

        for separator in ["\n", "\r\n", "\r", "\t", "\u{2028}", "\u{2029}", "\u{85}", "\u{B}", "\u{C}"] {
            let entry = SavedAnalysis(id: UUID(), createdAt: modern.createdAt, source: "  cafe\u{301}" + separator + "😀  text  ", analysis: legacy.analysis)
            let raw = try encoder.encode(entry)
            let title = NotebookMenuSelection.previewTitle(for: entry, dateLabel: "DATE")
            try check(Data(title.utf8) == Data("DATE · cafe\u{301} 😀 text".utf8)
                && !title.contains(where: { $0.isNewline || $0 == "\t" }), "preview collapses all line/control whitespace and preserves nonwhitespace raw Unicode")
            let afterTitle = try encoder.encode(entry)
            try check(afterTitle == raw, "preview never changes stored record bytes")
        }
        let emptyTitle = SavedAnalysis(id: UUID(), createdAt: modern.createdAt, source: " \r\n\t", analysis: legacy.analysis)
        try check(NotebookMenuSelection.previewTitle(for: emptyTitle, dateLabel: "DATE") == "DATE", "blank preview keeps date without a misleading empty separator")
        let family = "👩‍💻"
        let longTitle = SavedAnalysis(id: UUID(), createdAt: modern.createdAt,
            source: "e\u{301}" + String(repeating: family, count: 60), analysis: legacy.analysis)
        let compact = NotebookMenuSelection.previewTitle(for: longTitle, dateLabel: "DATE")
        let expectedPrefix = "DATE · e\u{301}" + String(repeating: family, count: 54)
        try check(Data(compact.utf8) == Data(expectedPrefix.utf8), "55-grapheme display prefix keeps NFD/emoji sequences whole without becoming a protocol length check")
        let clusterSource = "a" + String(repeating: "\u{301}", count: 4_096)
        let clusterEntry = SavedAnalysis(id: UUID(), createdAt: modern.createdAt, source: clusterSource, analysis: legacy.analysis)
        let clusterTitle = NotebookMenuSelection.previewTitle(for: clusterEntry, dateLabel: "DATE")
        let clipped = "DATE · a" + String(repeating: "\u{301}", count: NotebookMenuSelection.maximumPreviewScalars - 1)
        try check(clusterTitle.utf8.elementsEqual(clipped.utf8), "preview clips even inside a cluster at the exact scalar bound")
        let padded = SavedAnalysis(id: UUID(), createdAt: modern.createdAt,
            source: "A" + String(repeating: " ", count: 54) + "hidden", analysis: legacy.analysis)
        try check(NotebookMenuSelection.previewTitle(for: padded, dateLabel: "D") == "D · A",
            "compact whitespace only after counting 55 characters and discard pending trailing space")
        try check(clusterSource.count == 1 && clusterTitle.unicodeScalars.count <= "DATE · ".unicodeScalars.count + NotebookMenuSelection.maximumPreviewScalars
            && Data(clusterEntry.source.utf8) == Data(clusterSource.utf8), "one huge grapheme cannot create an unbounded menu caption; raw history remains unchanged")
        let a = SavedAnalysis(id: UUID(), createdAt: modern.createdAt, source: "same\r\ntext", analysis: legacy.analysis)
        let b = SavedAnalysis(id: UUID(), createdAt: modern.createdAt, source: "same text", analysis: legacy.analysis)
        let aTitle = NotebookMenuSelection.previewTitle(for: a, dateLabel: "DATE")
        let bTitle = NotebookMenuSelection.previewTitle(for: b, dateLabel: "DATE")
        let aItem = NotebookMenuSelection.item(for: a, title: aTitle), bItem = NotebookMenuSelection.item(for: b, title: bTitle)
        for hint in [-1, 0, 1, 2, Int.max] {
            try check(NotebookMenuSelection.entry(for: aItem, in: [b, a], indexHint: hint)?.id == a.id
                && NotebookMenuSelection.entry(for: aItem, in: [b], indexHint: hint) == nil,
                "only a matching UUID can satisfy a valid, stale or out-of-range hint")
        }
        try check(NotebookMenuSelection.entry(for: nil, in: [a], indexHint: 0) == nil,
            "a picker index alone never grants selection")
        try check(aTitle == bTitle && NotebookMenuSelection.entry(for: aItem, in: [b, a])?.id == a.id
            && NotebookMenuSelection.entry(for: bItem, in: [a, b])?.id == b.id, "colliding normalized preview labels still resolve distinct original UUIDs")

        // Use a real temporary notebook to prove filtering never changes the write target.
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("notebook.json")
        try bytes.write(to: file)
        let store = NotebookStore(file: file)
        _ = NotebookSearch.ordered(store.entries, by: .oldestFirst)
        let filtered = NotebookSearch.results(in: store.entries, query: "café")
        let item = NotebookMenuSelection.item(for: filtered[0], title: "same display title")
        try check(NotebookMenuSelection.entry(for: item, in: store.entries)?.id == modern.id, "filtered row resolves by UUID in full store")
        let afterSearch = try Data(contentsOf: file)
        try check(afterSearch == bytes && !FileManager.default.fileExists(atPath: file.appendingPathExtension("lock").path), "search neither writes notebook nor creates sidecar")
        try store.delete(id: NotebookMenuSelection.entry(for: item, in: store.entries)!.id)
        try check(NotebookStore(file: file).entries.map(\.id) == [legacy.id], "deleting filtered result preserves hidden record")
        print("Notebook search checks passed")
    }
}
