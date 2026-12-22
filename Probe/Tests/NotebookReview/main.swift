import Foundation

func check(_ condition: @autoclosure () -> Bool, _ message: String) throws {
    if !condition() { throw AppError.message("TEST FAILED: \(message)") }
}

/// Deterministic test input only. The application uses system randomness.
struct ReviewTestGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1
        return state
    }
}

/// Byte-aware identity preserves canonical Unicode differences and duplicate cards.
struct ReviewCardFingerprint: Hashable {
    let recordID: UUID
    let prompt: Data
    let answer: Data
}

func reviewCards(_ input: NotebookReviewSession) -> [ReviewCardFingerprint] {
    var round = input
    while round.hasPrevious { round.previous() }
    var result: [ReviewCardFingerprint] = []
    while true {
        round.revealAnswer()
        result.append(ReviewCardFingerprint(recordID: round.currentID, prompt: Data(round.prompt.utf8), answer: Data(round.answer!.utf8)))
        guard round.hasNext else { return result }
        round.next()
    }
}

func cardCounts(_ cards: [ReviewCardFingerprint]) -> [ReviewCardFingerprint: Int] {
    cards.reduce(into: [:]) { $0[$1, default: 0] += 1 }
}

@main struct NotebookReviewChecks {
    static func checkEligibility() throws {
        for text in ["", " \t\r\n", "\u{85}\u{A0}\u{2028}\u{3000}", "\u{200B}", " \u{301}", "\u{200D}",
                     "\u{FEFF}", " \u{0} ", " e\u{301} ", " 🇨🇳 ", " \u{1D165} "] {
            let entries = [SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 0), source: text,
                analysis: Analysis(translation: text,
                    expressions: [.init(phrase: "phrase", meaning: "m", usage: "u", example: text)],
                    vocabulary: [.init(word: "word", partOfSpeech: "n", meaning: text)]))]
            for mode in NotebookReviewSession.Mode.allCases {
                for direction in NotebookReviewSession.Direction.allCases {
                    let expected = (mode == .sentences && direction == .englishToMeaning)
                        || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    try check(NotebookReviewSession.hasCards(in: entries, mode: mode, direction: direction) == expected,
                        "availability preserves Foundation whitespace classification")
                    let round = NotebookReviewSession(entries: entries, mode: mode, direction: direction)
                    try check((round != nil) == expected, "full deck agrees with historical trimming")
                }
            }
        }
    }

    static func main() throws {
        try checkEligibility()
        let first = SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 123),
            source: "A cafe\u{301}.\nSecond line.", analysis: Analysis(translation: "Saved translation", expressions: [],
                vocabulary: [.init(word: "café", partOfSpeech: "noun", meaning: "Saved meaning")], sentenceExplanation: "Saved explanation"))
        let legacy = SavedAnalysis(id: UUID(), createdAt: first.createdAt,
            source: String(repeating: "😀", count: 10_001), analysis: Analysis(translation: "Historical translation", expressions: []))
        try check(NotebookReviewSession(entries: []) == nil, "empty list cannot start a practice round")

        var session = NotebookReviewSession(entries: [first, legacy])!
        try check(session.currentID == first.id && session.index == 0 && session.count == 2, "round starts at first record")
        try check(session.answer == nil && !session.isAnswerVisible, "initial prompt has no analysis")
        try check(Array(session.source.utf8) == Array(first.source.utf8), "prompt preserves decomposed original bytes and newlines")
        try check(!session.hasPrevious && session.hasNext, "first navigation bounds")
        session.previous()
        try check(session.index == 0 && session.answer == nil, "previous at start is a no-op")
        session.revealAnswer()
        try check(session.answer == first.analysis.displayText, "reveal uses all saved sections without a new analysis")
        session.revealAnswer()
        try check(session.answer == first.analysis.displayText, "reveal is idempotent")
        session.next()
        try check(session.currentID == legacy.id && session.answer == nil && !session.isAnswerVisible, "next hides previous answer")
        try check(session.hasPrevious && !session.hasNext && session.source.utf16.count > SelectedTextLimit.maximumUTF16Units, "history retains over-limit original without live capture checks")
        session.revealAnswer()
        try check(session.answer == legacy.analysis.displayText && session.answer!.contains("此历史收藏未包含"), "legacy missing sections remain honest")
        session.next()
        try check(session.currentID == legacy.id && session.answer != nil, "end does not wrap or erase current reveal")
        session.previous()
        try check(session.currentID == first.id && session.answer == nil, "backward navigation also hides answers")

        var selected = NotebookReviewSession(entries: [first, legacy], startingAt: legacy.id)!
        try check(selected.index == 1 && selected.answer == nil, "explicit visible UUID chooses starting record")
        try check(NotebookReviewSession(entries: [first, legacy], startingAt: UUID())!.currentID == first.id, "missing starting UUID uses first record")
        var single = NotebookReviewSession(entries: [first])!
        single.revealAnswer()
        single.next()
        single.previous()
        try check(!single.hasPrevious && !single.hasNext && single.answer == first.analysis.displayText, "single-record boundaries preserve revealed answer")

        let context = SavedAnalysis(id: UUID(), createdAt: first.createdAt, source: "A cafe\u{301} keeps a record.",
            analysis: Analysis(translation: "Whole-sentence answer must stay hidden", expressions: [], vocabulary: [
                .init(word: "cafe\u{301}", partOfSpeech: "noun", meaning: "First contextual meaning"),
                .init(word: "record", partOfSpeech: "noun", meaning: "Second word meaning")]))
        let otherContext = SavedAnalysis(id: UUID(), createdAt: first.createdAt, source: "Another café context.",
            analysis: Analysis(translation: "Different translation", expressions: [], vocabulary: [
                .init(word: "café", partOfSpeech: "noun", meaning: "Different contextual meaning")]))
        let blanks = SavedAnalysis(id: UUID(), createdAt: first.createdAt, source: "Unchanged historical fields",
            analysis: Analysis(translation: "Historical", expressions: [], vocabulary: [
                .init(word: " \n", partOfSpeech: "noun", meaning: "meaning"),
                .init(word: "word", partOfSpeech: "", meaning: "meaning"),
                .init(word: "word", partOfSpeech: "noun", meaning: "\u{2003}")]))
        let emptyWords = SavedAnalysis(id: UUID(), createdAt: first.createdAt, source: "No separate vocabulary.",
            analysis: Analysis(translation: "Simple sentence", expressions: [], vocabulary: []))
        let noWords = [legacy, emptyWords, blanks]
        try check(!NotebookReviewSession.hasCards(in: noWords, mode: .vocabulary)
            && NotebookReviewSession(entries: noWords, mode: .vocabulary) == nil, "missing and blank historical vocabulary creates no invented cards")
        try check(NotebookReviewSession.hasCards(in: noWords, mode: .sentences), "history without usable words still supports sentence recall")
        let wordRecords = [legacy, context, blanks, otherContext]
        try check(NotebookReviewSession.hasCards(in: wordRecords, mode: .vocabulary), "usable saved words enable vocabulary practice")
        var words = NotebookReviewSession(entries: wordRecords, startingAt: legacy.id, mode: .vocabulary)!
        try check(words.mode == .vocabulary && words.count == 3 && words.currentID == context.id && words.index == 0,
            "word mode preserves record/word order, skips unusable cards and falls back from an ineligible start")
        try check(words.answer == nil && words.prompt.contains("原文语境")
            && !words.prompt.contains("First contextual meaning") && !words.prompt.contains(context.analysis.translation), "word prompt hides all saved meanings and sentence translation")
        try check(Data(words.prompt.utf8).range(of: Data(context.source.utf8)) != nil, "word prompt keeps original context bytes")
        words.revealAnswer()
        try check(words.answer == "cafe\u{301}  [noun]\nFirst contextual meaning"
            && !words.answer!.contains("Second word meaning"), "reveal shows only the current saved word and meaning")
        try check(Data(words.answer!.utf8).range(of: Data("cafe\u{301}".utf8)) != nil, "word bytes are not canonically rewritten")
        words.next()
        try check(words.currentID == context.id && words.index == 1 && words.answer == nil && words.prompt.hasPrefix("生词\nrecord\n"),
            "words from one record remain separate cards and reset reveal")
        words.revealAnswer()
        try check(words.answer == "record  [noun]\nSecond word meaning", "second word uses its own saved meaning")
        words.next()
        words.revealAnswer()
        try check(words.currentID == otherContext.id && words.answer == "café  [noun]\nDifferent contextual meaning",
            "same word in a different context is not merged")
        words.previous()
        try check(words.answer == nil && words.currentID == context.id, "word backward navigation hides answers")
        let selectedWords = NotebookReviewSession(entries: wordRecords, startingAt: otherContext.id, mode: .vocabulary)!
        try check(selectedWords.index == 2 && selectedWords.answer == nil, "selected record UUID starts at that record's first eligible word")

        let phrase = Analysis.Expression(phrase: "cafe\u{301} au lait", meaning: "Saved phrase meaning", usage: "Saved usage", example: "Saved example.")
        let secondPhrase = Analysis.Expression(phrase: "in stride", meaning: "Second phrase meaning", usage: "Second usage", example: "Second example.")
        let expressionRecord = SavedAnalysis(id: UUID(), createdAt: first.createdAt,
            source: "She ordered cafe\u{301} au lait and took it in stride.", analysis: Analysis(translation: "Sentence translation stays hidden",
                expressions: [phrase, secondPhrase], vocabulary: [], sentenceExplanation: "Saved explanation"))
        let historicalPhrase = Analysis.Expression(phrase: phrase.phrase, meaning: "Old contextual meaning", usage: "Old usage", example: "Old example.")
        let historicalExpressions = SavedAnalysis(id: UUID(), createdAt: first.createdAt, source: "Historical original context",
            analysis: Analysis(translation: "Old translation", expressions: [historicalPhrase]))
        let blankExpressions = SavedAnalysis(id: UUID(), createdAt: first.createdAt, source: "No usable expressions",
            analysis: Analysis(translation: "Saved translation", expressions: [
                .init(phrase: "\n", meaning: "meaning", usage: "usage", example: "example"),
                .init(phrase: "phrase", meaning: "", usage: "usage", example: "example"),
                .init(phrase: "phrase", meaning: "meaning", usage: "\u{2003}", example: "example"),
                .init(phrase: "phrase", meaning: "meaning", usage: "usage", example: " ")]))
        try check(!NotebookReviewSession.hasCards(in: [first, blankExpressions], mode: .expressions)
            && NotebookReviewSession(entries: [first, blankExpressions], mode: .expressions) == nil, "empty or incomplete expressions cannot create invented practice cards")
        let expressionRecords = [first, expressionRecord, blankExpressions, historicalExpressions]
        var expressions = NotebookReviewSession(entries: expressionRecords, startingAt: first.id, mode: .expressions)!
        try check(NotebookReviewSession.hasCards(in: expressionRecords, mode: .expressions)
            && expressions.count == 3 && expressions.currentID == expressionRecord.id, "expression cards preserve record and expression order")
        try check(expressions.prompt.hasPrefix("固定表达\n") && expressions.answer == nil
            && !expressions.prompt.contains(phrase.meaning) && !expressions.prompt.contains(phrase.usage)
            && !expressions.prompt.contains(phrase.example), "expression prompt hides all explanatory fields")
        try check(Data(expressions.prompt.utf8).range(of: Data(expressionRecord.source.utf8)) != nil, "expression prompt preserves exact context bytes")
        expressions.revealAnswer()
        try check(expressions.answer == "cafe\u{301} au lait\n释义：Saved phrase meaning\n用法：Saved usage\n例句：Saved example."
            && !expressions.answer!.contains(secondPhrase.meaning), "only the selected expression answer is revealed")
        expressions.next()
        try check(expressions.answer == nil && expressions.currentID == expressionRecord.id && expressions.prompt.contains(secondPhrase.phrase), "next expression in same record hides previous answer")
        expressions.next()
        try check(expressions.answer == nil && expressions.currentID == historicalExpressions.id
            && expressions.prompt.hasPrefix("历史表达（旧记录未区分固定搭配）"), "old expressions retain historical qualification instead of asserting fixed collocations")
        expressions.revealAnswer()
        try check(expressions.answer == historicalPhrase.displayText, "same phrase in another context retains its saved meaning")
        expressions.previous()
        try check(expressions.answer == nil && expressions.currentID == expressionRecord.id, "expression backward navigation resets reveal")
        let selectedExpressions = NotebookReviewSession(entries: expressionRecords, startingAt: historicalExpressions.id, mode: .expressions)!
        try check(selectedExpressions.index == 2 && selectedExpressions.answer == nil, "expression practice honors eligible selected record")

        var markOnly = NotebookReviewSession(entries: [context], mode: .vocabulary, direction: .meaningToEnglish)!
        markOnly.revealAnswer()
        markOnly.setRecallDraft("draft e\u{301}\r\n", forRound: markOnly.roundID, cardIndex: markOnly.index)
        let beforeMark = markOnly
        for expected in [true, false] {
            markOnly.togglePracticeMark()
            try check(markOnly.isCurrentMarked == expected && markOnly.index == beforeMark.index
                && markOnly.roundID == beforeMark.roundID && markOnly.revealedCount == beforeMark.revealedCount
                && markOnly.firstUnrevealedIndex == beforeMark.firstUnrevealedIndex
                && markOnly.prompt.utf8.elementsEqual(beforeMark.prompt.utf8)
                && markOnly.answer == beforeMark.answer && markOnly.pronunciationText == beforeMark.pronunciationText
                && markOnly.currentRecallDraft.utf8.elementsEqual(beforeMark.currentRecallDraft.utf8),
                "mark-only refresh preserves card, draft, visibility, speech and coverage")
        }

        var markedWords = NotebookReviewSession(entries: [context], mode: .vocabulary)!
        try check(markedWords.markedCount == 0 && markedWords.markedRound() == nil, "fresh round has no marks or empty re-practice round")
        markedWords.togglePracticeMark()
        try check(markedWords.markedCount == 0, "unrevealed card cannot be marked")
        markedWords.revealAnswer()
        markedWords.togglePracticeMark()
        try check(markedWords.isCurrentMarked && markedWords.markedCount == 1, "revealed card can be marked")
        markedWords.next()
        try check(markedWords.currentID == context.id && !markedWords.isCurrentMarked && markedWords.markedCount == 1,
            "another word from same UUID has an independent mark")
        markedWords.revealAnswer()
        markedWords.togglePracticeMark()
        try check(markedWords.markedCount == 2, "two cards sharing record UUID can both be marked")
        markedWords.togglePracticeMark()
        var oneMarked = markedWords.markedRound()!
        try check(oneMarked.count == 1 && oneMarked.mode == .vocabulary && oneMarked.index == 0
            && oneMarked.answer == nil && oneMarked.markedCount == 0, "derived round contains only marked cards and clears reveal/marks")
        oneMarked.revealAnswer()
        try check(oneMarked.answer == "cafe\u{301}  [noun]\nFirst contextual meaning", "unmarked second word does not leak into derived round")
        try check(markedWords.index == 1 && markedWords.markedCount == 1 && markedWords.answer != nil,
            "creating a derived round leaves the old round unchanged")
        markedWords.previous()
        try check(markedWords.isCurrentMarked && markedWords.answer == nil, "marks survive navigation while answers hide")
        markedWords.togglePracticeMark()
        try check(markedWords.markedCount == 1, "hidden previously marked card still requires reveal before unmarking")
        markedWords.revealAnswer()
        markedWords.togglePracticeMark()
        try check(markedWords.markedRound() == nil, "unmarking the last card removes marked round availability")

        var outOfOrder = NotebookReviewSession(entries: wordRecords, startingAt: otherContext.id, mode: .vocabulary)!
        outOfOrder.revealAnswer()
        outOfOrder.togglePracticeMark()
        outOfOrder.previous()
        outOfOrder.previous()
        outOfOrder.revealAnswer()
        outOfOrder.togglePracticeMark()
        var orderedMarks = outOfOrder.markedRound()!
        try check(orderedMarks.count == 2 && orderedMarks.currentID == context.id, "marked round follows deck order rather than marking order")
        orderedMarks.next()
        orderedMarks.revealAnswer()
        try check(orderedMarks.currentID == otherContext.id && orderedMarks.answer == "café  [noun]\nDifferent contextual meaning",
            "marked subset preserves separate contextual meanings")
        orderedMarks.togglePracticeMark()
        var repeatedMarked = orderedMarks.markedRound()!
        repeatedMarked.revealAnswer()
        try check(repeatedMarked.count == 1 && repeatedMarked.currentID == otherContext.id
            && repeatedMarked.answer == "café  [noun]\nDifferent contextual meaning", "another marked round uses new snapshot positions without stale indexes")

        var markedExpressions = NotebookReviewSession(entries: [expressionRecord], mode: .expressions)!
        markedExpressions.revealAnswer()
        markedExpressions.togglePracticeMark()
        markedExpressions.next()
        try check(!markedExpressions.isCurrentMarked, "expressions in one record also have independent marks")
        markedExpressions.revealAnswer()
        markedExpressions.togglePracticeMark()
        var expressionRound = markedExpressions.markedRound()!
        try check(expressionRound.mode == .expressions && expressionRound.count == 2 && expressionRound.answer == nil, "marked expression round keeps mode and hides answers")
        expressionRound.next()
        expressionRound.revealAnswer()
        try check(expressionRound.answer == secondPhrase.displayText, "expression subset retains exact card content")

        let duplicateWords = SavedAnalysis(id: UUID(), createdAt: first.createdAt, source: context.source,
            analysis: Analysis(translation: "Saved translation", expressions: [], vocabulary: [
                context.analysis.vocabulary![0], context.analysis.vocabulary![0], context.analysis.vocabulary![1]]))
        for (mode, records) in [(NotebookReviewSession.Mode.sentences, [first, legacy, context]),
                                (.vocabulary, [duplicateWords, otherContext]), (.expressions, expressionRecords)] {
            let originalRound = NotebookReviewSession(entries: records, mode: mode)!
            var generator = ReviewTestGenerator(state: 42)
            let shuffled = originalRound.shuffledRound(using: &generator)
            try check(shuffled.mode == mode && shuffled.count == originalRound.count
                && shuffled.index == 0 && shuffled.answer == nil && shuffled.markedCount == 0, "shuffle restarts each mode with hidden answers and empty marks")
            try check(cardCounts(reviewCards(shuffled)) == cardCounts(reviewCards(originalRound)), "shuffle preserves raw card content, identity and multiplicity")
        }
        let duplicateRound = NotebookReviewSession(entries: [duplicateWords], mode: .vocabulary)!
        let counts = cardCounts(reviewCards(duplicateRound))
        try check(duplicateRound.count == 3 && counts.values.sorted() == [1, 2], "identical word cards are retained as separate cards")
        var firstGenerator = ReviewTestGenerator(state: 123)
        var secondGenerator = ReviewTestGenerator(state: 123)
        try check(reviewCards(duplicateRound.shuffledRound(using: &firstGenerator)) == reviewCards(duplicateRound.shuffledRound(using: &secondGenerator)),
            "test generator makes verification reproducible")
        var orders: Set<[ReviewCardFingerprint]> = []
        for seed in 0..<16 {
            var generator = ReviewTestGenerator(state: UInt64(seed))
            orders.insert(reviewCards(duplicateRound.shuffledRound(using: &generator)))
        }
        try check(orders.count > 1, "fixture generators exercise actual permutations, not a no-op restart")
        let shuffledMarked = outOfOrder.shuffledRound()
        try check(shuffledMarked.answer == nil && shuffledMarked.markedCount == 0
            && outOfOrder.markedCount == 2 && outOfOrder.isAnswerVisible, "production shuffle clears new state without changing the old round")
        let subset = outOfOrder.markedRound()!
        var shuffledSubset = subset.shuffledRound()
        try check(shuffledSubset.count == 2 && cardCounts(reviewCards(shuffledSubset)) == cardCounts(reviewCards(subset)), "shuffling a marked subset never restores omitted cards")
        shuffledSubset.revealAnswer()
        let selectedFingerprint = reviewCards(shuffledSubset)[0]
        shuffledSubset.togglePracticeMark()
        try check(reviewCards(shuffledSubset.markedRound()!) == [selectedFingerprint], "marks after shuffle use the new position space")
        single.togglePracticeMark()
        let shuffledSingle = single.shuffledRound()
        try check(shuffledSingle.count == 1 && shuffledSingle.answer == nil && shuffledSingle.markedCount == 0
            && shuffledSingle.currentID == first.id && single.markedCount == 1, "single-card shuffle API safely resets state without losing the card")

        var reverseSentence = NotebookReviewSession(entries: [first, legacy], direction: .meaningToEnglish)!
        try check(reverseSentence.prompt == "已有译文\nSaved translation" && reverseSentence.answer == nil
            && !reverseSentence.prompt.contains(first.source), "reverse sentence shows only saved translation before reveal")
        reverseSentence.revealAnswer()
        try check(Data(reverseSentence.answer!.utf8).range(of: Data(first.source.utf8)) != nil, "reverse sentence reveals exact original English bytes")
        reverseSentence.next()
        try check(reverseSentence.answer == nil && reverseSentence.prompt == "已有译文\nHistorical translation", "reverse navigation hides old source and uses the next saved translation")
        reverseSentence.revealAnswer()
        try check(reverseSentence.answer!.contains("此历史收藏未包含句意解析。"), "reverse history keeps missing-section notices")
        let blankSource = SavedAnalysis(id: UUID(), createdAt: first.createdAt, source: " \n",
            analysis: Analysis(translation: "Saved translation", expressions: []))
        let blankTranslation = SavedAnalysis(id: UUID(), createdAt: first.createdAt, source: "Saved original",
            analysis: Analysis(translation: "\u{2003}", expressions: []))
        try check(NotebookReviewSession(entries: [blankSource, blankTranslation], direction: .meaningToEnglish) == nil
            && !NotebookReviewSession.hasCards(in: [blankSource, blankTranslation], mode: .sentences, direction: .meaningToEnglish), "unusable historical source/translation cannot create reverse sentence cards")
        try check(NotebookReviewSession(entries: [blankSource, blankTranslation])!.count == 2, "forward historical behavior remains unchanged")
        let reverseFallback = NotebookReviewSession(entries: [blankSource, first], startingAt: blankSource.id, direction: .meaningToEnglish)!
        try check(reverseFallback.currentID == first.id && reverseFallback.count == 1, "reverse selected-record fallback skips unusable sentence fields")

        var reverseWords = NotebookReviewSession(entries: [context], mode: .vocabulary, direction: .meaningToEnglish)!
        try check(reverseWords.prompt == "生词释义\nFirst contextual meaning" && reverseWords.answer == nil
            && !reverseWords.prompt.contains(context.source) && !reverseWords.prompt.contains("noun"), "reverse word hides word/POS/context and other answers")
        reverseWords.revealAnswer()
        try check(Data(reverseWords.answer!.utf8).range(of: Data(context.source.utf8)) != nil
            && reverseWords.answer!.contains("First contextual meaning") && !reverseWords.answer!.contains("Second word meaning"), "reverse word reveal uses exact context and only current item analysis")
        reverseWords.next()
        try check(reverseWords.prompt == "生词释义\nSecond word meaning" && reverseWords.answer == nil, "reverse word navigation resets visibility and question")
        var reverseExpressions = NotebookReviewSession(entries: expressionRecords, mode: .expressions, direction: .meaningToEnglish)!
        try check(reverseExpressions.prompt == "固定表达释义\nSaved phrase meaning" && reverseExpressions.answer == nil
            && !reverseExpressions.prompt.contains(phrase.phrase) && !reverseExpressions.prompt.contains(phrase.usage)
            && !reverseExpressions.prompt.contains(phrase.example), "reverse expression hides phrase/context/usage/example before reveal")
        reverseExpressions.revealAnswer()
        try check(Data(reverseExpressions.answer!.utf8).range(of: Data(expressionRecord.source.utf8)) != nil
            && reverseExpressions.answer!.contains(phrase.displayText), "reverse expression reveals saved phrase, use and raw context")
        let oldReverse = NotebookReviewSession(entries: [historicalExpressions], mode: .expressions, direction: .meaningToEnglish)!
        try check(oldReverse.prompt.hasPrefix("历史表达（旧记录未区分固定搭配）释义"), "reverse historical expression still avoids fixed-collocation assertion")
        let quotedMeaning = SavedAnalysis(id: UUID(), createdAt: first.createdAt, source: "A café original.",
            analysis: Analysis(translation: "示例译文", expressions: [], vocabulary: [.init(word: "café", partOfSpeech: "noun", meaning: "café 是咖啡馆")]))
        try check(NotebookReviewSession(entries: [quotedMeaning], mode: .vocabulary, direction: .meaningToEnglish)!.prompt == "生词释义\ncafé 是咖啡馆", "reverse prompts do not redact English already present in saved meanings")

        for (mode, records) in [(NotebookReviewSession.Mode.sentences, [first, legacy]),
                                (.vocabulary, wordRecords), (.expressions, expressionRecords)] {
            var originalReverse = NotebookReviewSession(entries: records, mode: mode, direction: .meaningToEnglish)!
            originalReverse.revealAnswer()
            let originalAnswer = originalReverse.answer
            originalReverse.togglePracticeMark()
            var reverseMarked = originalReverse.markedRound()!
            try check(reverseMarked.direction == .meaningToEnglish && reverseMarked.mode == mode
                && reverseMarked.answer == nil && reverseMarked.markedCount == 0, "marked rounds retain reverse direction and reset visibility")
            reverseMarked.revealAnswer()
            try check(reverseMarked.answer == originalAnswer, "reverse marked round keeps the exact selected answer")
            var generator = ReviewTestGenerator(state: 99)
            let reverseShuffle = originalReverse.shuffledRound(using: &generator)
            try check(reverseShuffle.direction == .meaningToEnglish && reverseShuffle.mode == mode
                && reverseShuffle.answer == nil && reverseShuffle.markedCount == 0
                && cardCounts(reviewCards(reverseShuffle)) == cardCounts(reviewCards(originalReverse)), "shuffle preserves reverse direction and byte-aware card multiplicity in every mode")
        }

        // Pronunciation exposes only the English already visible in the card direction.
        for mode in NotebookReviewSession.Mode.allCases {
            let records = mode == .expressions ? expressionRecords : [first, legacy]
            var forward = NotebookReviewSession(entries: records, mode: mode)!
            let expected: String
            switch mode {
            case .sentences: expected = records[0].source
            case .vocabulary: expected = records[0].analysis.vocabulary![0].word
            case .expressions: expected = phrase.phrase
            }
            try check(Data(forward.pronunciationText!.utf8) == Data(expected.utf8), "forward pronunciation uses exact current sentence/word/phrase, not analysis or extra context")
            forward.revealAnswer()
            try check(Data(forward.pronunciationText!.utf8) == Data(expected.utf8), "reveal does not expand pronunciation to saved explanations")
            var reverse = NotebookReviewSession(entries: records, mode: mode, direction: .meaningToEnglish)!
            try check(reverse.pronunciationText == nil, "reverse English cannot be read aloud before reveal in every mode")
            reverse.revealAnswer()
            try check(Data(reverse.pronunciationText!.utf8) == Data(expected.utf8), "reverse reveal unlocks exact saved English only")
            reverse.togglePracticeMark()
            let marked = reverse.markedRound()!
            var rng = ReviewTestGenerator(state: 17)
            let shuffled = reverse.shuffledRound(using: &rng)
            try check(marked.pronunciationText == nil && shuffled.pronunciationText == nil, "derived reverse rounds relock pronunciation with the hidden answer")
            if reverse.hasNext {
                reverse.next()
                try check(reverse.pronunciationText == nil, "reverse navigation cannot leak the next card through audio")
                reverse.previous()
                try check(reverse.pronunciationText == nil, "returning to a card requires revealing again before audio")
            }
        }
        let oldSpeech = NotebookReviewSession(entries: [legacy])!
        try check(oldSpeech.pronunciationText!.utf16.count > SelectedTextLimit.maximumUTF16Units, "historical long source stays intact; playback alone rejects it")

        // Short rounds cut actual card positions, not record UUIDs or distinct words.
        let largeDeck = (0..<25).map { i in
            SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: Double(i)),
                source: "Raw cafe\u{301} context \(i).", analysis: Analysis(translation: "Meaning \(i)",
                    expressions: [phrase, secondPhrase],
                    vocabulary: [.init(word: "cafe\u{301}", partOfSpeech: "noun", meaning: "Context \(i)"),
                                 .init(word: "repeat", partOfSpeech: "verb", meaning: "Repeated \(i)"),
                                 .init(word: "repeat", partOfSpeech: "verb", meaning: "Repeated \(i)")],
                    sentenceExplanation: "Explanation \(i)"))
        }
        for mode in NotebookReviewSession.Mode.allCases {
            for direction in NotebookReviewSession.Direction.allCases {
                let full = NotebookReviewSession(entries: largeDeck, startingAt: largeDeck[2].id, mode: mode, direction: direction)!
                let explicitAll = NotebookReviewSession(entries: largeDeck, startingAt: largeDeck[2].id, mode: mode, direction: direction, size: .all)!
                try check(full.index == explicitAll.index && reviewCards(full) == reviewCards(explicitAll), "default all preserves complete deck and selected starting index")
                for size in [NotebookReviewSession.RoundSize.ten, .twenty] {
                    var short = NotebookReviewSession(entries: largeDeck, startingAt: largeDeck[2].id, mode: mode, direction: direction, size: size)!
                    let expected = Array(reviewCards(full).dropFirst(full.index).prefix(size.maximumCards!))
                    try check(short.index == 0 && !short.hasPrevious && short.count == size.maximumCards!
                        && short.currentID == largeDeck[2].id && short.direction == direction && short.mode == mode
                        && short.answer == nil && short.markedCount == 0, "bounded round starts at selected record with reset state in every mode/direction")
                    try check(reviewCards(short) == expected, "short round retains exact ordered raw cards including shared UUIDs and duplicate words")
                    short.revealAnswer()
                    short.togglePracticeMark()
                    try check(short.markedRound()!.count == 1, "marking one card in a short round never includes its sibling cards")
                    var rng = ReviewTestGenerator(state: 123)
                    try check(cardCounts(reviewCards(short.shuffledRound(using: &rng))) == cardCounts(expected), "shuffle never grows a bounded round or changes card multiplicity")
                }
                let last = NotebookReviewSession(entries: largeDeck, startingAt: largeDeck.last!.id, mode: mode, direction: direction, size: .ten)!
                let lastFull = NotebookReviewSession(entries: largeDeck, startingAt: largeDeck.last!.id, mode: mode, direction: direction)!
                try check(reviewCards(last) == Array(reviewCards(lastFull).dropFirst(lastFull.index)) && last.count < 10,
                    "short round near end does not wrap or fill from earlier records")
                let fallback = NotebookReviewSession(entries: largeDeck, startingAt: UUID(), mode: mode, direction: direction, size: .ten)!
                try check(fallback.currentID == largeDeck[0].id && fallback.count == 10, "missing selection falls back to first eligible card before limiting")
            }
        }
        try check(NotebookReviewSession(entries: [], size: .ten) == nil, "short empty deck still cannot start")

        // Reveal coverage counts actual card positions, not navigation or record identities.
        for mode in NotebookReviewSession.Mode.allCases {
            for direction in NotebookReviewSession.Direction.allCases {
                var coverage = NotebookReviewSession(entries: largeDeck, startingAt: largeDeck[2].id, mode: mode, direction: direction)!
                try check(coverage.index > 0 && coverage.revealedCount == 0 && !coverage.hasRevealedAll,
                    "starting in the middle does not fabricate earlier coverage")
                coverage.revealAnswer()
                coverage.revealAnswer()
                coverage.togglePracticeMark()
                try check(coverage.revealedCount == 1 && !coverage.hasRevealedAll, "repeat reveal/mark counts only one actual card")
                let firstID = coverage.currentID
                coverage.next()
                try check(coverage.revealedCount == 1 && coverage.answer == nil, "navigation retains prior coverage but hides current answer")
                coverage.revealAnswer()
                try check(coverage.revealedCount == 2, "second card counts independently even within one record")
                if mode != .sentences { try check(coverage.currentID == firstID, "focused fixture uses sibling cards from the same record") }
                coverage.previous()
                coverage.revealAnswer()
                try check(coverage.revealedCount == 2, "revisiting a revealed card cannot inflate count")
                while coverage.hasPrevious { coverage.previous() }
                try check(coverage.revealedCount == 2, "moving across unvisited cards is not revealing them")
                while true {
                    coverage.revealAnswer()
                    if !coverage.hasNext { break }
                    coverage.next()
                }
                try check(coverage.revealedCount == coverage.count && coverage.hasRevealedAll,
                    "all-revealed flag requires every immutable card position")
                coverage.previous()
                try check(coverage.hasRevealedAll && coverage.answer == nil && !coverage.isAnswerVisible,
                    "coverage does not override the hidden current answer")
                if direction == .meaningToEnglish { try check(coverage.pronunciationText == nil, "past coverage cannot unlock reverse answer audio") }
                let marked = coverage.markedRound()!
                var rng = ReviewTestGenerator(state: 333)
                let shuffled = coverage.shuffledRound(using: &rng)
                let fresh = NotebookReviewSession(entries: largeDeck, mode: mode, direction: direction, size: .ten)!
                for nextRound in [marked, shuffled, fresh] {
                    try check(nextRound.revealedCount == 0 && !nextRound.hasRevealedAll && nextRound.answer == nil,
                        "fresh/marked/shuffled/short rounds have zero reveal coverage and hidden answers")
                }
                try check(coverage.hasRevealedAll && coverage.revealedCount == coverage.count,
                    "derived rounds do not mutate original coverage")
            }
        }

        for mode in NotebookReviewSession.Mode.allCases {
            for direction in NotebookReviewSession.Direction.allCases {
                var gaps = NotebookReviewSession(entries: largeDeck, startingAt: largeDeck[2].id, mode: mode, direction: direction)!
                let originalCards = reviewCards(gaps)
                let originalStart = gaps.index
                var unstarted = gaps
                unstarted.goToFirstUnrevealed()
                try check(unstarted.index == 0 && unstarted.revealedCount == 0 && unstarted.answer == nil,
                    "jump before any reveal does not fabricate a coverage event")
                gaps.revealAnswer()
                gaps.togglePracticeMark()
                try check(gaps.firstUnrevealedIndex == 0, "middle-start reveal leaves earlier card gaps")
                gaps.goToFirstUnrevealed()
                try check(gaps.index == 0 && gaps.answer == nil && gaps.revealedCount == 1 && gaps.markedCount == 1,
                    "jump moves to earliest gap without reveal/coverage/mark changes")
                if direction == .meaningToEnglish { try check(gaps.pronunciationText == nil, "jump never reveals English through reverse audio") }
                gaps.goToFirstUnrevealed()
                try check(gaps.index == 0 && gaps.answer == nil && gaps.revealedCount == 1, "already at first gap is a no-op")
                gaps.revealAnswer()
                try check(gaps.firstUnrevealedIndex == 1, "first gap advances only after explicit reveal")
                gaps.goToFirstUnrevealed()
                gaps.revealAnswer()
                let expectedGap = originalStart == 2 ? 3 : 2
                try check(gaps.firstUnrevealedIndex == expectedGap, "gap navigation skips a position revealed earlier out of order")
                while gaps.firstUnrevealedIndex != nil {
                    gaps.goToFirstUnrevealed()
                    try check(gaps.answer == nil, "jumped card requires explicit reveal")
                    gaps.revealAnswer()
                }
                let finalIndex = gaps.index, finalAnswer = gaps.answer
                gaps.goToFirstUnrevealed()
                try check(gaps.hasRevealedAll && gaps.firstUnrevealedIndex == nil && gaps.index == finalIndex
                    && gaps.answer == finalAnswer && gaps.revealedCount == gaps.count && gaps.markedCount == 1,
                    "all-covered jump is a no-op and does not erase answer or marks")
                try check(reviewCards(gaps) == originalCards, "gap navigation preserves byte-aware card order/multiplicity and raw history")
                let fresh = NotebookReviewSession(entries: largeDeck, mode: mode, direction: direction, size: .ten)!
                let marked = gaps.markedRound()!
                var rng = ReviewTestGenerator(state: 444)
                for derived in [fresh, marked, gaps.shuffledRound(using: &rng)] {
                    try check(derived.firstUnrevealedIndex == 0 && derived.revealedCount == 0,
                        "new/short/marked/shuffled gaps are local to the fresh bounded deck")
                }
            }
        }

        // Compare each gap to a full history scan, including long runs revealed before earlier gaps.
        var gapRound = NotebookReviewSession(entries: largeDeck, mode: .vocabulary)!
        var seen = Array(repeating: false, count: gapRound.count)
        for position in seen.indices {
            if !position.isMultiple(of: 13) {
                gapRound.revealAnswer()
                seen[position] = true
            }
            try check(gapRound.firstUnrevealedIndex == seen.firstIndex(of: false), "later reveals do not advance an earlier gap")
            if gapRound.hasNext { gapRound.next() }
        }
        let prior = gapRound
        for position in seen.indices where !seen[position] {
            gapRound.goToFirstUnrevealed()
            try check(gapRound.index == position && gapRound.answer == nil, "gap jump targets the earliest missing position")
            gapRound.revealAnswer()
            seen[position] = true
            gapRound.hideAnswer()
            gapRound.revealAnswer()
            try check(gapRound.firstUnrevealedIndex == seen.firstIndex(of: false) && gapRound.revealedCount == seen.filter { $0 }.count,
                "closing a gap skips previously revealed runs without double-counting")
        }
        try check(gapRound.firstUnrevealedIndex == nil && gapRound.hasRevealedAll && prior.firstUnrevealedIndex == 0
            && !prior.hasRevealedAll, "copy advances independently through the final gap")

        var lastHole = NotebookReviewSession(entries: largeDeck, mode: .vocabulary, direction: .meaningToEnglish)!
        lastHole.next()
        while true {
            lastHole.revealAnswer()
            lastHole.revealAnswer()
            guard lastHole.hasNext else { break }
            lastHole.next()
        }
        let suffixCopy = lastHole
        lastHole.goToFirstUnrevealed()
        try check(lastHole.firstUnrevealedIndex == 0 && lastHole.revealedCount == lastHole.count - 1
            && lastHole.pronunciationText == nil, "one gap ahead of a complete suffix stays hidden")
        lastHole.revealAnswer()
        lastHole.next()
        lastHole.revealAnswer()
        try check(lastHole.hasRevealedAll && lastHole.revealedCount == lastHole.count
            && suffixCopy.firstUnrevealedIndex == 0 && suffixCopy.revealedCount == suffixCopy.count - 1,
            "final gap absorbs the suffix exactly once without changing a copy")

        // Ordered restart retains the current deck, including derived subsets and permutations.
        for mode in NotebookReviewSession.Mode.allCases {
            for direction in NotebookReviewSession.Direction.allCases {
                var base = NotebookReviewSession(entries: largeDeck, startingAt: largeDeck[2].id,
                    mode: mode, direction: direction, size: .ten)!
                base.revealAnswer(); base.togglePracticeMark()
                base.next(); base.revealAnswer(); base.togglePracticeMark()
                var rng = ReviewTestGenerator(state: 1818)
                for var current in [base, NotebookReviewSession(entries: largeDeck, startingAt: largeDeck[2].id, mode: mode, direction: direction)!, base.markedRound()!, base.shuffledRound(using: &rng)] {
                    let expected = reviewCards(current)
                    current.revealAnswer(); current.togglePracticeMark()
                    if current.hasNext { current.next(); current.revealAnswer() }
                    let oldIndex = current.index, oldAnswer = current.answer
                    let oldMarked = current.markedCount, oldRevealed = current.revealedCount
                    let restarted = current.restartedRound()
                    try check(reviewCards(restarted) == expected && restarted.mode == mode && restarted.direction == direction,
                        "ordered restart preserves byte-aware deck order, multiplicity, mode and direction without expanding subsets")
                    try check(restarted.index == 0 && restarted.answer == nil && !restarted.isAnswerVisible
                        && restarted.markedCount == 0 && restarted.revealedCount == 0 && restarted.firstUnrevealedIndex == 0,
                        "ordered restart resets position, answer, marks and reveal coverage")
                    if direction == .meaningToEnglish { try check(restarted.pronunciationText == nil, "ordered reverse restart locks audio") }
                    try check(current.index == oldIndex && current.answer == oldAnswer && current.markedCount == oldMarked
                        && current.revealedCount == oldRevealed, "ordered restart does not mutate prior session state")
                    try check(reviewCards(restarted.restartedRound()) == expected, "repeated ordered restart preserves exact current snapshot")
                }
                var single = NotebookReviewSession(entries: [largeDeck[0]], mode: mode, direction: direction)!
                single.revealAnswer(); single.togglePracticeMark()
                let one = single.markedRound()!.restartedRound()
                try check(one.count == 1 && one.index == 0 && one.answer == nil && one.markedCount == 0
                    && one.revealedCount == 0, "single-card subset supports ordered restart")
            }
        }

        // Short projection must match the full selected suffix on sparse historical fields.
        let sparse = largeDeck.enumerated().map { index, entry in
            SavedAnalysis(id: entry.id, createdAt: entry.createdAt, source: index % 4 == 0 ? " \r\n" : entry.source,
                analysis: Analysis(translation: index % 3 == 0 ? "" : entry.analysis.translation,
                    expressions: index % 5 == 0 ? [] : [.init(phrase: "", meaning: "m", usage: "u", example: "e")] + entry.analysis.expressions,
                    vocabulary: index % 3 == 0 ? nil : [.init(word: " ", partOfSpeech: "noun", meaning: "m")] + (entry.analysis.vocabulary ?? [])))
        }
        for mode in NotebookReviewSession.Mode.allCases {
            for direction in NotebookReviewSession.Direction.allCases {
                for id in [nil, sparse[0].id, sparse[1].id, sparse[12].id, sparse.last!.id, UUID()] {
                    let full = NotebookReviewSession(entries: sparse, startingAt: id, mode: mode, direction: direction)!
                    let fullCards = reviewCards(full)
                    for size in [NotebookReviewSession.RoundSize.ten, .twenty] {
                        let bounded = NotebookReviewSession(entries: sparse, startingAt: id, mode: mode, direction: direction, size: size)!
                        let expected = Array(fullCards.dropFirst(full.index).prefix(size.maximumCards!))
                        try check(reviewCards(bounded) == expected && bounded.index == 0 && bounded.answer == nil
                            && bounded.markedCount == 0 && bounded.revealedCount == 0,
                            "bounded projection matches full selected suffix on sparse history, missing/unusable/end selections and raw sibling cards")
                    }
                }
            }
        }
        let dense = SavedAnalysis(id: UUID(), createdAt: first.createdAt, source: "Dense cafe\u{301} 😀",
            analysis: Analysis(translation: "saved", expressions: (0..<30).map {
                .init(phrase: "phrase \($0)", meaning: "meaning \($0)", usage: "usage", example: "example")
            }, vocabulary: (0..<30).map { .init(word: "word\($0)", partOfSpeech: "noun", meaning: "meaning \($0)") }))
        for mode in [NotebookReviewSession.Mode.vocabulary, .expressions] {
            for direction in NotebookReviewSession.Direction.allCases {
                let full = NotebookReviewSession(entries: [dense], mode: mode, direction: direction)!
                for size in [NotebookReviewSession.RoundSize.ten, .twenty] {
                    let bounded = NotebookReviewSession(entries: [dense], startingAt: dense.id, mode: mode, direction: direction, size: size)!
                    try check(reviewCards(bounded) == Array(reviewCards(full).prefix(size.maximumCards!)),
                        "quota can stop within one record without losing ordered distinct sibling-card content")
                }
            }
        }
        let unusable = SavedAnalysis(id: UUID(), createdAt: first.createdAt, source: " ",
            analysis: Analysis(translation: "", expressions: [], vocabulary: nil))
        for mode in [NotebookReviewSession.Mode.vocabulary, .expressions] {
            try check(NotebookReviewSession(entries: [unusable], mode: mode, size: .ten) == nil,
                "bounded empty focused projection cannot construct a round")
        }
        try check(NotebookReviewSession(entries: [unusable], direction: .meaningToEnglish, size: .ten) == nil,
            "bounded reverse sentence eligibility remains strict")
        // Re-hide changes current visibility, not past reveal coverage or same-card work.
        for mode in NotebookReviewSession.Mode.allCases {
            for direction in NotebookReviewSession.Direction.allCases {
                var hiddenAgain = NotebookReviewSession(entries: [dense], mode: mode, direction: direction)!
                let identity = hiddenAgain.roundID, id = hiddenAgain.currentID
                let prompt = Data(hiddenAgain.prompt.utf8), source = Data(hiddenAgain.source.utf8)
                let draft = "same-card draft cafe\u{301} 😀\r\n"
                try check(hiddenAgain.setRecallDraft(draft, forRound: identity, cardIndex: 0), "re-hide fixture owns same card")
                hiddenAgain.hideAnswer()
                try check(hiddenAgain.revealedCount == 0 && hiddenAgain.answer == nil, "hiding an unseen answer does not fabricate coverage")
                hiddenAgain.revealAnswer(); hiddenAgain.togglePracticeMark()
                let answer = Data(hiddenAgain.answer!.utf8), count = hiddenAgain.count
                let audio = hiddenAgain.pronunciationText
                hiddenAgain.hideAnswer(); hiddenAgain.hideAnswer()
                try check(!hiddenAgain.isAnswerVisible && hiddenAgain.answer == nil && hiddenAgain.index == 0
                    && hiddenAgain.roundID == identity && hiddenAgain.currentID == id && hiddenAgain.count == count
                    && hiddenAgain.revealedCount == 1 && hiddenAgain.markedCount == 1 && hiddenAgain.isCurrentMarked
                    && Data(hiddenAgain.currentRecallDraft.utf8) == Data(draft.utf8)
                    && Data(hiddenAgain.prompt.utf8) == prompt && Data(hiddenAgain.source.utf8) == source,
                    "repeat hide preserves exact card, private draft, mark and prior explicit reveal event")
                try check(direction == .meaningToEnglish ? hiddenAgain.pronunciationText == nil : hiddenAgain.pronunciationText == audio,
                    "re-hide relocks reverse audio while forward English remains available")
                hiddenAgain.revealAnswer()
                try check(Data(hiddenAgain.answer!.utf8) == answer && hiddenAgain.revealedCount == 1,
                    "re-reveal restores saved answer without double-counting card")
            }
        }
        // Private drafts are per card position and cannot affect stored answers or edit newer rounds.
        let privateDraft = "PRIVATE_RECALL_DRAFT_ONLY cafe\u{301} 😀\r\n  <literal>  "
        for mode in NotebookReviewSession.Mode.allCases {
            for direction in NotebookReviewSession.Direction.allCases {
                var draftRound = NotebookReviewSession(entries: largeDeck, mode: mode, direction: direction)!
                let identity = draftRound.roundID, firstID = draftRound.currentID
                let prompt = Data(draftRound.prompt.utf8), audio = draftRound.pronunciationText
                try check(draftRound.setRecallDraft(privateDraft, forRound: identity, cardIndex: 0), "current editor draft accepted")
                try check(Data(draftRound.currentRecallDraft.utf8) == Data(privateDraft.utf8)
                    && Data(draftRound.prompt.utf8) == prompt && draftRound.answer == nil
                    && draftRound.pronunciationText == audio && draftRound.revealedCount == 0 && draftRound.markedCount == 0,
                    "raw draft editing never reveals, changes saved prompt/audio, marks or coverage")
                draftRound.next()
                if mode != .sentences { try check(draftRound.currentID == firstID, "focused siblings share source UUID in draft fixture") }
                try check(draftRound.currentRecallDraft.isEmpty, "sibling cards have independent draft slots")
                try check(!draftRound.setRecallDraft("stale", forRound: identity, cardIndex: 0), "late edit cannot target previous card")
                try check(draftRound.setRecallDraft("second\r\n", forRound: identity, cardIndex: 1), "second card draft accepted")
                draftRound.previous()
                try check(Data(draftRound.currentRecallDraft.utf8) == Data(privateDraft.utf8), "navigation restores first raw draft")
                try check(!draftRound.setRecallDraft("wrong round", forRound: UUID(), cardIndex: 0)
                    && !draftRound.setRecallDraft("invalid index", forRound: identity, cardIndex: -1), "stale round and invalid position rejected")
                draftRound.revealAnswer(); draftRound.togglePracticeMark()
                draftRound.next(); draftRound.revealAnswer(); draftRound.togglePracticeMark()
                try check(draftRound.currentRecallDraft == "second\r\n" && draftRound.roundID == identity
                    && draftRound.revealedCount == 2 && draftRound.markedCount == 2, "explicit reveal/mark retains drafts and round identity")
                var copied = draftRound
                try check(copied.setRecallDraft("copy-only", forRound: identity, cardIndex: copied.index)
                    && draftRound.currentRecallDraft == "second\r\n", "value-copy draft mutation does not affect original")
                var rng = ReviewTestGenerator(state: 44)
                for var fresh in [draftRound.restartedRound(), draftRound.markedRound()!, draftRound.shuffledRound(using: &rng),
                    NotebookReviewSession(entries: largeDeck, mode: mode, direction: direction, size: .ten)!] {
                    try check(fresh.roundID != identity && !fresh.setRecallDraft("stale", forRound: identity, cardIndex: fresh.index),
                        "new/derived round rejects editor from old round")
                    while true {
                        try check(fresh.currentRecallDraft.isEmpty && fresh.revealedCount == 0 && fresh.markedCount == 0,
                            "fresh/short/marked/shuffled/ordered snapshots discard every old draft without learning effects")
                        guard fresh.hasNext else { break }
                        fresh.next()
                    }
                }
                var gaps = NotebookReviewSession(entries: largeDeck, startingAt: largeDeck[2].id, mode: mode, direction: direction)!
                let oldPosition = gaps.index
                try check(gaps.setRecallDraft(privateDraft, forRound: gaps.roundID, cardIndex: oldPosition), "middle draft accepted")
                gaps.goToFirstUnrevealed()
                try check(gaps.index == 0 && gaps.currentRecallDraft.isEmpty
                    && !gaps.setRecallDraft("late gap", forRound: gaps.roundID, cardIndex: oldPosition)
                    && gaps.revealedCount == 0, "gap navigation changes draft binding without revealing or accepting stale editor")
            }
        }
        var oneDraft = NotebookReviewSession(entries: [first])!
        let longPrivateDraft = privateDraft + String(repeating: "😀", count: 10_001)
        try check(oneDraft.setRecallDraft(longPrivateDraft, forRound: oneDraft.roundID, cardIndex: 0), "private draft has no provider input limit")
        oneDraft.next(); oneDraft.previous()
        try check(Data(oneDraft.currentRecallDraft.utf8) == Data(longPrivateDraft.utf8), "boundary no-op preserves unnormalized over-provider-bound private draft")
        oneDraft.revealAnswer()
        try check(oneDraft.setRecallDraft(" \r\n\t", forRound: oneDraft.roundID, cardIndex: 0)
            && oneDraft.currentRecallDraft == " \r\n\t", "draft whitespace is user data, not normalized")
        try check(oneDraft.setRecallDraft("", forRound: oneDraft.roundID, cardIndex: 0)
            && oneDraft.currentRecallDraft.isEmpty && oneDraft.revealedCount == 1, "empty edit clears only draft, not prior reveal event")
        // Open and practice from an isolated notebook. The round must never mutate its file.
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("notebook.json")
        let encoder = JSONEncoder()
        let bytes = try encoder.encode([first, legacy])
        try bytes.write(to: file)
        let store = NotebookStore(file: file)
        let expressionFile = directory.appendingPathComponent("expressions.json")
        let expressionBytes = try encoder.encode(expressionRecords)
        try expressionBytes.write(to: expressionFile)
        let expressionStore = NotebookStore(file: expressionFile)
        var storedExpressions = NotebookReviewSession(entries: expressionStore.entries, mode: .expressions)!
        storedExpressions.revealAnswer()
        storedExpressions.togglePracticeMark()
        storedExpressions.hideAnswer()
        try check(storedExpressions.answer == nil && storedExpressions.revealedCount == 1 && storedExpressions.markedCount == 1, "stored snapshot re-hide keeps past events without writing")
        var storedMarked = storedExpressions.markedRound()!
        storedMarked.revealAnswer()
        try check(storedMarked.answer == phrase.displayText, "stored expression mark uses original saved content")
        storedExpressions.goToFirstUnrevealed()
        let shuffledStored = storedExpressions.shuffledRound()
        try check(shuffledStored.count == storedExpressions.count, "stored expression shuffle remains a read-only snapshot")
        let afterExpressions = try Data(contentsOf: expressionFile)
        try check(afterExpressions == expressionBytes && !FileManager.default.fileExists(atPath: expressionFile.appendingPathExtension("lock").path), "expression practice never rewrites or locks historical notebook")
        selected = NotebookReviewSession(entries: store.entries, startingAt: legacy.id)!
        selected.revealAnswer()
        selected.togglePracticeMark()
        let markedSentence = selected.markedRound()!
        try check(markedSentence.mode == .sentences && markedSentence.count == 1 && markedSentence.currentID == legacy.id
            && markedSentence.revealedCount == 0 && markedSentence.answer == nil, "marked sentence round keeps historical source and hides analysis")
        var storedWords = NotebookReviewSession(entries: store.entries, mode: .vocabulary)!
        storedWords.revealAnswer()
        try check(storedWords.answer == "café  [noun]\nSaved meaning", "actual stored vocabulary supplies the contextual answer")
        selected.previous()
        selected.revealAnswer()
        _ = NotebookReviewSession(entries: store.entries)!.restartedRound()
        let afterPractice = try Data(contentsOf: file)
        try check(afterPractice == bytes && !FileManager.default.fileExists(atPath: file.appendingPathExtension("lock").path), "practice leaves notebook bytes and sidecar untouched")
        selected.setRecallDraft("fixture draft", forRound: selected.roundID, cardIndex: selected.index)
        try store.delete(confirmed: first, selectedID: selected.currentID)
        try check(selected.currentRecallDraft == "fixture draft", "confirmed deletion preserves the current draft")
        try check(store.entries.count == 1 && selected.count == 2 && selected.currentID == first.id,
            "external store changes do not replace a practice snapshot")
        try check(selected.answer == first.analysis.displayText, "snapshot retains the original saved answer after deletion")
        let retainedRestart = selected.restartedRound()
        try check(retainedRestart.count == 2 && retainedRestart.currentID == first.id
            && retainedRestart.answer == nil, "ordered restart after deletion retains old snapshot instead of reading current store")
        print("Notebook review checks passed")
    }
}
