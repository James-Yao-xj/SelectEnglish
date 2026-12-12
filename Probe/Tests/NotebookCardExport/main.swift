import Foundation

func check(_ condition: @autoclosure () -> Bool, _ message: String) throws {
    if !condition() { throw AppError.message("TEST FAILED: \(message)") }
}

/// Use Python's independent standard CSV parser; no spreadsheet or native app is opened.
func parsed(_ file: URL) throws -> [[String]] {
    let process = Process(), pipe = Pipe()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = ["python3", "-c", "import csv,json,sys; csv.field_size_limit(50*1024*1024); f=open(sys.argv[1],encoding='utf-8',newline=''); print(json.dumps(list(csv.reader(f)),ensure_ascii=False))", file.path]
    process.standardOutput = pipe
    try process.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    try check(process.terminationStatus == 0, "independent CSV consumer exits successfully")
    return try JSONDecoder().decode([[String]].self, from: data)
}

struct CardExportTestGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 { state = state &* 6_364_136_223_846_793_005 &+ 1; return state }
}

@main struct CardExportChecks {
    static func main() throws {
        let quoteEdges = "\"\u{301}, \"\u{FE0F}, \"\u{200D}, e\u{301}\", \"\u{301}\"\", \"\u{300}\r\nnext"
        let literal = "=HYPERLINK(\"https://example.invalid\",\"literal\")\r\n cafe\u{301} 😀\t +text" + quoteEdges
        let word = Analysis.Vocabulary(word: "+formula-looking" + quoteEdges, partOfSpeech: "noun", meaning: "=saved \"meaning\",\r\n literal" + quoteEdges)
        let phrase = Analysis.Expression(phrase: "@phrase" + quoteEdges, meaning: "旧释义,\nquoted \"text\"", usage: "usage\rline", example: "example\r\nline")
        let first = SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 0), source: literal,
            analysis: Analysis(translation: "译文,\r\n下一行" + quoteEdges, expressions: [phrase], vocabulary: [word, word], sentenceExplanation: "解析"))
        let legacy = SavedAnalysis(id: UUID(), createdAt: first.createdAt, source: String(repeating: "😀", count: 10_001),
            analysis: Analysis(translation: "旧译文", expressions: [phrase]))
        let entries = [first, legacy]
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let protected = directory.appendingPathComponent("live")
        try FileManager.default.createDirectory(at: protected, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let live = protected.appendingPathComponent("notebook.json")
        let original = try JSONEncoder().encode(entries)
        try original.write(to: live)
        let store = NotebookStore(file: live)
        var active = NotebookReviewSession(entries: entries, mode: .vocabulary)!
        active.revealAnswer(); active.togglePracticeMark()
        for mode in NotebookReviewSession.Mode.allCases {
            for direction in NotebookReviewSession.Direction.allCases {
                let format = NotebookExport.Format.reviewCards(mode: mode, direction: direction)
                let file = directory.appendingPathComponent("cards.csv")
                try NotebookExport.write(store.entries, to: file, format: format, protectedDirectory: protected)
                let rows = try parsed(file)
                try check(rows.first == ["Question", "Answer"] && rows.allSatisfy { $0.count == 2 }, "standard quoted CSV parses into exactly two fields")
                var expected = NotebookReviewSession(entries: entries, mode: mode, direction: direction)!
                var index = 1
                while true {
                    let front = "Question\n" + expected.prompt
                    expected.revealAnswer()
                    let back = "Answer\n" + expected.answer!
                    try check(Data(rows[index][0].utf8) == Data(front.utf8) && Data(rows[index][1].utf8) == Data(back.utf8),
                        "all-mode/direction card fields preserve raw Unicode, comma, quote, tabs and CR/LF without executing markup")
                    try check(rows[index][0].hasPrefix("Question\n") && rows[index][1].hasPrefix("Answer\n"),
                        "formula-looking saved material never starts a data cell")
                    index += 1
                    guard expected.hasNext else { break }
                    expected.next()
                }
                try check(rows.count == expected.count + 1 && index == rows.count, "all eligible cards and contextual duplicates retained in record/card order")
                let after = try Data(contentsOf: live)
                try check(after == original && store.entries.map(\.id) == entries.map(\.id)
                    && !FileManager.default.fileExists(atPath: live.appendingPathExtension("lock").path), "CSV export never writes or locks notebook")
            }
        }
        try check(active.index == 0 && active.answer != nil && active.revealedCount == 1 && active.markedCount == 1,
            "CSV formatter does not mutate an already active round")
        let larger = (0..<25).map { index in
            SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: Double(index)), source: "Context \(index)\r\n" + literal, analysis: first.analysis)
        }
        let shortActive = NotebookReviewSession(entries: larger, mode: .vocabulary, size: .ten)!
        let allCards = directory.appendingPathComponent("all-cards.csv")
        try NotebookExport.write(larger, to: allCards, format: .reviewCards(mode: .vocabulary, direction: .englishToMeaning), protectedDirectory: protected)
        let largeRows = try parsed(allCards)
        try check(shortActive.count == 10 && largeRows.count == 51 && shortActive.revealedCount == 0,
            "CSV contains all50 eligible cards despite an independent active10-card round")
        // A current-deck export must preserve exact subsets/permutations, not rebuild by record ID.
        for mode in NotebookReviewSession.Mode.allCases {
            for direction in NotebookReviewSession.Direction.allCases {
                var short = NotebookReviewSession(entries: larger, startingAt: larger[2].id,
                    mode: mode, direction: direction, size: .ten)!
                short.revealAnswer(); short.togglePracticeMark()
                short.next(); short.revealAnswer(); short.togglePracticeMark()
                var rng = CardExportTestGenerator(state: 707)
                var single = short.markedRound()!
                single.togglePracticeMark() // Hidden answer: no accidental mark change.
                single.revealAnswer(); single.togglePracticeMark()
                single = single.markedRound()!
                let full = NotebookReviewSession(entries: larger, startingAt: larger[2].id, mode: mode, direction: direction)!
                for deck in [full, short, short.markedRound()!, short.shuffledRound(using: &rng), single] {
                    let oldIndex = deck.index, oldMarks = deck.markedCount, oldReveals = deck.revealedCount
                    let oldPrompt = Data(deck.prompt.utf8), oldAnswer = deck.answer.map { Data($0.utf8) }
                    let csv = try NotebookCardExport.data(for: deck)
                    let target = directory.appendingPathComponent("current-round.csv")
                    try csv.write(to: target)
                    let rows = try parsed(target)
                    try check(rows.count == deck.count + 1 && rows.allSatisfy { $0.count == 2 },
                        "current round retains exact card count/multiplicity without subset expansion")
                    var expected = deck
                    while expected.hasPrevious { expected.previous() }
                    for index in 1..<rows.count {
                        let front = "Question\n" + expected.prompt
                        expected.revealAnswer()
                        let back = "Answer\n" + expected.answer!
                        try check(Data(rows[index][0].utf8) == Data(front.utf8) && Data(rows[index][1].utf8) == Data(back.utf8),
                            "current deck CSV preserves order/direction/raw bytes and full answers from index zero")
                        expected.next()
                    }
                    try check(deck.index == oldIndex && deck.markedCount == oldMarks && deck.revealedCount == oldReveals
                        && Data(deck.prompt.utf8) == oldPrompt && deck.answer.map { Data($0.utf8) } == oldAnswer,
                        "export leaves caller position, marks, coverage, prompt and reveal state unchanged")
                    if direction == .meaningToEnglish && !deck.isAnswerVisible {
                        try check(deck.pronunciationText == nil, "export does not unlock hidden reverse audio")
                    }
                    let exact = try NotebookCardExport.data(for: deck, byteLimit: csv.count)
                    try check(exact == csv, "current deck shares inclusive output byte bound")
                    var limited = false
                    do { _ = try NotebookCardExport.data(for: deck, byteLimit: csv.count - 1) }
                    catch { limited = error.localizedDescription.contains("大小上限") }
                    try check(limited, "current deck rejects output above the same byte budget")
                }
            }
        }
        let storedAfterDecks = try Data(contentsOf: live)
        try check(storedAfterDecks == original && !FileManager.default.fileExists(atPath: live.appendingPathExtension("lock").path),
            "current-deck formatting never modifies or locks the notebook")
        // Exercise the exact-deck production writer with temporary files and existing targets.
        var selected = shortActive
        selected.revealAnswer(); selected.togglePracticeMark()
        selected.next(); selected.revealAnswer(); selected.togglePracticeMark()
        let markedDeck = selected.markedRound()!
        let deckFile = directory.appendingPathComponent("selected-deck.csv")
        try NotebookExport.write(markedDeck, to: deckFile, protectedDirectory: protected)
        let writtenDeck = try Data(contentsOf: deckFile)
        let expectedDeck = try NotebookCardExport.data(for: markedDeck)
        let writtenRows = try parsed(deckFile)
        try check(writtenDeck == expectedDeck && writtenRows.count == 3,
            "production deck writer saves only two marked shared-record cards, not the full short or record deck")
        var oneMarked = markedDeck
        oneMarked.revealAnswer(); oneMarked.togglePracticeMark()
        let oneDeck = oneMarked.markedRound()!
        try NotebookExport.write(oneDeck, to: deckFile, protectedDirectory: protected)
        let replacedRows = try parsed(deckFile)
        try check(replacedRows.count == 2 && oneDeck.answer == nil && oneDeck.revealedCount == 0,
            "explicit deck replacement contains only new one-card snapshot and does not reveal caller")
        var failedWrite = false
        do { try NotebookExport.write(markedDeck, to: directory, protectedDirectory: protected) }
        catch { failedWrite = true }
        try check(failedWrite && selected.index == 1 && selected.markedCount == 2 && selected.revealedCount == 2,
            "actual deck IO failure preserves source session")
        let protectedAlias = directory.appendingPathComponent("protected-alias")
        try FileManager.default.createSymbolicLink(at: protectedAlias, withDestinationURL: protected)
        for target in [live, protectedAlias.appendingPathComponent("notebook.json")] {
            var denied = false
            do { try NotebookExport.write(markedDeck, to: target, protectedDirectory: protected) }
            catch { denied = error.localizedDescription.contains("数据目录") }
            try check(denied, "deck writer shares early protected live-file and symlink-directory guard")
        }
        let liveAfterWriter = try Data(contentsOf: live)
        try check(liveAfterWriter == original && !FileManager.default.fileExists(atPath: live.appendingPathExtension("lock").path),
            "successful, failed and blocked deck writes preserve notebook and sidecar")
        let damagedFile = protected.appendingPathComponent("damaged.json")
        let damagedBytes = Data("Not a notebook".utf8)
        try damagedBytes.write(to: damagedFile)
        let damagedStore = NotebookStore(file: damagedFile)
        try NotebookExport.write(markedDeck, to: deckFile, protectedDirectory: damagedStore.storageDirectory)
        let damagedAfter = try Data(contentsOf: damagedFile)
        try check(damagedStore.loadError != nil && damagedAfter == damagedBytes,
            "existing frozen deck can export independently of later unreadable notebook without repairing or writing it")
        var privateRound = NotebookReviewSession(entries: store.entries, mode: .vocabulary, direction: .meaningToEnglish)!
        let draftSentinel = "PRIVATE_RECALL_DRAFT_MUST_NEVER_LEAVE_ROUND cafe\u{301} 😀\r\n"
        try check(privateRound.setRecallDraft(draftSentinel, forRound: privateRound.roundID, cardIndex: privateRound.index),
            "private draft fixture accepted without revealing reverse answer")
        let draftOutput = directory.appendingPathComponent("draft-free-round.csv")
        try NotebookExport.write(privateRound, to: draftOutput, protectedDirectory: protected)
        let roundCSV = try Data(contentsOf: draftOutput)
        for bytes in [roundCSV, try NotebookExport.data(for: store.entries, format: .studyText),
                      try NotebookExport.data(for: store.entries, format: .jsonBackup)] {
            try check(bytes.range(of: Data("PRIVATE_RECALL_DRAFT_MUST_NEVER_LEAVE_ROUND".utf8)) == nil, "private draft excluded from CSV, TXT and JSON output protocols")
        }
        let storeAfterDraft = try Data(contentsOf: live)
        try check(Data(privateRound.currentRecallDraft.utf8) == Data(draftSentinel.utf8)
            && privateRound.answer == nil && privateRound.pronunciationText == nil && privateRound.revealedCount == 0
            && storeAfterDraft == original && !FileManager.default.fileExists(atPath: live.appendingPathExtension("lock").path),
            "export does not clear, reveal, speak, persist or count private draft")
        let stripped = privateRound.restartedRound()
        try check(stripped.currentRecallDraft.isEmpty && stripped.roundID != privateRound.roundID,
            "native export can freeze saved cards without retaining private edit state")
        let data = try NotebookCardExport.data(for: [first], mode: .sentences, direction: .englishToMeaning)
        let fullSnapshot = NotebookReviewSession(entries: [first], mode: .sentences)!
        let fromSnapshot = try NotebookCardExport.data(for: fullSnapshot)
        try check(fromSnapshot == data, "existing record API and equivalent full-round API preserve identical CSV bytes")
        let exact = try NotebookCardExport.data(for: [first], mode: .sentences, direction: .englishToMeaning, byteLimit: data.count)
        try check(exact == data, "output byte budget is inclusive")
        for limit in [0, data.count - 1] {
            var rejected = false
            do { _ = try NotebookCardExport.data(for: [first], mode: .sentences, direction: .englishToMeaning, byteLimit: limit) }
            catch { rejected = error.localizedDescription.contains("大小上限") }
            try check(rejected, "bounded CSV rejects oversized output before destination write")
        }
        let existing = directory.appendingPathComponent("keep.csv")
        let sentinel = Data("existing export stays intact".utf8)
        try sentinel.write(to: existing)
        var failed = false
        do { try NotebookExport.write([legacy], to: existing, format: .reviewCards(mode: .vocabulary, direction: .englishToMeaning), protectedDirectory: protected) }
        catch { failed = error.localizedDescription.contains("没有可导出") }
        let preserved = try Data(contentsOf: existing)
        try check(failed && preserved == sentinel, "no eligible cards does not overwrite an existing file")
        var blocked = false
        do { try NotebookExport.write(entries, to: live, format: .reviewCards(mode: .sentences, direction: .englishToMeaning), protectedDirectory: protected) }
        catch { blocked = error.localizedDescription.contains("数据目录") }
        let final = try Data(contentsOf: live)
        try check(blocked && final == original, "CSV shares protected destination guard before writing")
        print("Notebook CSV card export checks passed (independent Python parser; temporary files only)")
    }
}
