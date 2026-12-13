import Foundation

/// Keep one read-only practice snapshot. Navigation does not read or write files.
struct NotebookReviewSession {
    enum Mode: Int, CaseIterable, Equatable {
        case sentences, vocabulary, expressions

        var title: String {
            switch self {
            case .sentences: return "整句回忆"
            case .vocabulary: return "生词回忆"
            case .expressions: return "表达回忆"
            }
        }
    }

    enum Direction: Int, CaseIterable, Equatable {
        case englishToMeaning, meaningToEnglish

        var title: String {
            switch self {
            case .englishToMeaning: return "看英文忆释义"
            case .meaningToEnglish: return "看释义忆英文"
            }
        }
    }

    enum RoundSize: Int, CaseIterable {
        case all, ten, twenty

        var title: String {
            switch self {
            case .all: return "全部卡片"
            case .ten: return "最多 10 张"
            case .twenty: return "最多 20 张"
            }
        }
        var maximumCards: Int? {
            switch self {
            case .all: return nil
            case .ten: return 10
            case .twenty: return 20
            }
        }
    }

    private enum Content {
        case sentence
        case vocabulary(Analysis.Vocabulary)
        case expression(Analysis.Expression)
    }

    /// Each card retains its source record; repeated terms keep their own context.
    private struct Card {
        let entry: SavedAnalysis
        let content: Content
    }

    /// Transient edit ownership, separate from source-record UUIDs; never persisted or exported.
    let roundID = UUID()
    private let cards: [Card]
    let mode: Mode
    let direction: Direction
    private(set) var index: Int
    private(set) var isAnswerVisible = false
    /// Positions identify cards within this immutable snapshot, including cards from one record.
    private var markedIndices: Set<Int> = []
    /// Only explicit reveals beyond the first gap need individual storage.
    private var revealsBeyondGap: Set<Int> = []
    /// Positions before this cursor have all been revealed in this immutable round.
    private var revealedPrefixCount = 0
    private var recallDrafts: [Int: String] = [:]

    /// Start at the requested record's first card, or the first available card.
    /// A list with no cards for this mode cannot start. Historical records are not revalidated.
    init?(entries: [SavedAnalysis], startingAt id: UUID? = nil, mode: Mode = .sentences, direction: Direction = .englishToMeaning, size: RoundSize = .all) {
        let maximum = size.maximumCards
        // Short rounds take a suffix. Full rounds retain earlier cards for Previous.
        var start = 0
        var result: [Card] = []
        if let maximum {
            result.reserveCapacity(maximum)
            if let id {
                start = entries.firstIndex {
                    $0.id == id && Self.hasCards(in: [$0], mode: mode, direction: direction)
                } ?? 0
            }
        } else if mode == .sentences && direction == .englishToMeaning {
            result.reserveCapacity(entries.count)
        }
        let limit = maximum ?? Int.max
        entryLoop: for entry in entries.dropFirst(start) {
            switch mode {
            case .sentences:
                if Self.isUsableSentence(entry, direction: direction) {
                    result.append(Card(entry: entry, content: .sentence))
                    if result.count == limit { break entryLoop }
                }
            case .vocabulary:
                for word in entry.analysis.vocabulary ?? [] where Self.isUsableWord(word) {
                    result.append(Card(entry: entry, content: .vocabulary(word)))
                    if result.count == limit { break entryLoop }
                }
            case .expressions:
                for expression in entry.analysis.expressions where Self.isUsableExpression(expression) {
                    result.append(Card(entry: entry, content: .expression(expression)))
                    if result.count == limit { break entryLoop }
                }
            }
        }
        self.init(cards: result, mode: mode, direction: direction)
        if maximum == nil, let id {
            index = result.firstIndex { $0.entry.id == id } ?? 0
        }
    }

    private init?(cards: [Card], mode: Mode, direction: Direction) {
        guard !cards.isEmpty else { return nil }
        self.cards = cards
        self.mode = mode
        self.direction = direction
        index = 0
    }

    /// Check availability without building a full practice snapshot.
    static func hasCards(in entries: [SavedAnalysis], mode: Mode, direction: Direction = .englishToMeaning) -> Bool {
        switch mode {
        case .sentences: return entries.contains { isUsableSentence($0, direction: direction) }
        case .vocabulary: return entries.contains { ($0.analysis.vocabulary ?? []).contains(where: isUsableWord) }
        case .expressions: return entries.contains { $0.analysis.expressions.contains(where: isUsableExpression) }
        }
    }

    private static func isUsableSentence(_ entry: SavedAnalysis, direction: Direction) -> Bool {
        direction == .englishToMeaning || (hasText(entry.source) && hasText(entry.analysis.translation))
    }

    private static func isUsableWord(_ word: Analysis.Vocabulary) -> Bool {
        hasText(word.word) && hasText(word.partOfSpeech) && hasText(word.meaning)
    }

    private static func isUsableExpression(_ expression: Analysis.Expression) -> Bool {
        hasText(expression.phrase) && hasText(expression.meaning) && hasText(expression.usage) && hasText(expression.example)
    }

    private static let nonBlank = CharacterSet.whitespacesAndNewlines.inverted

    private static func hasText(_ value: String) -> Bool {
        value.rangeOfCharacter(from: nonBlank) != nil
    }

    /// The user's private self-comparison text; never part of saved prompt/answer/speech data.
    var currentRecallDraft: String { recallDrafts[index] ?? "" }

    /// Accept only the card/round for which an editor was opened. No normalization or grading.
    @discardableResult mutating func setRecallDraft(_ text: String, forRound id: UUID, cardIndex: Int) -> Bool {
        guard roundID == id, index == cardIndex else { return false }
        if text.isEmpty { recallDrafts.removeValue(forKey: index) }
        else { recallDrafts[index] = text }
        return true
    }

    var count: Int { cards.count }
    /// The source record UUID. Several vocabulary cards can belong to the same record.
    var currentID: UUID { cards[index].entry.id }
    var source: String { cards[index].entry.source }
    /// English already available on this card. Reverse answers stay silent until reveal.
    /// Playback performs its own blank/UTF16 preflight; history remains unchanged.
    var pronunciationText: String? {
        guard direction == .englishToMeaning || isAnswerVisible else { return nil }
        switch cards[index].content {
        case .sentence: return source
        case .vocabulary(let word): return word.word
        case .expression(let expression): return expression.phrase
        }
    }

    var prompt: String {
        if direction == .meaningToEnglish {
            switch cards[index].content {
            case .sentence: return "已有译文\n\(cards[index].entry.analysis.translation)"
            case .vocabulary(let word): return "生词释义\n\(word.meaning)"
            case .expression(let expression):
                return "\(cards[index].entry.analysis.expressionHeading)释义\n\(expression.meaning)"
            }
        }
        switch cards[index].content {
        case .sentence: return "原文\n\(source)"
        case .vocabulary(let word): return "生词\n\(word.word)\n\n原文语境\n\(source)"
        case .expression(let expression):
            return "\(cards[index].entry.analysis.expressionHeading)\n\(expression.phrase)\n\n原文语境\n\(source)"
        }
    }
    /// Nil keeps all saved learning sections hidden until the explicit reveal action.
    var answer: String? {
        guard isAnswerVisible else { return nil }
        let explanation: String
        switch cards[index].content {
        case .sentence: explanation = cards[index].entry.analysis.displayText
        case .vocabulary(let word): explanation = "\(word.word)  [\(word.partOfSpeech)]\n\(word.meaning)"
        case .expression(let expression): explanation = expression.displayText
        }
        guard direction == .meaningToEnglish else { return explanation }
        switch cards[index].content {
        case .sentence: return "原文\n\(source)\n\n\(explanation)"
        case .vocabulary: return "生词\n\(explanation)\n\n原文语境\n\(source)"
        case .expression: return "\(cards[index].entry.analysis.expressionHeading)\n\(explanation)\n\n原文语境\n\(source)"
        }
    }
    var hasPrevious: Bool { index > 0 }
    var hasNext: Bool { index + 1 < cards.count }
    var revealedCount: Int { revealedPrefixCount + revealsBeyondGap.count }
    var hasRevealedAll: Bool { revealedPrefixCount == cards.count }
    var firstUnrevealedIndex: Int? {
        revealedPrefixCount < count ? revealedPrefixCount : nil
    }
    var markedCount: Int { markedIndices.count }
    var isCurrentMarked: Bool { markedIndices.contains(index) }

    mutating func revealAnswer() {
        isAnswerVisible = true
        guard index >= revealedPrefixCount else { return }
        if index > revealedPrefixCount {
            revealsBeyondGap.insert(index)
            return
        }
        // Fold consecutive out-of-order reveals into the prefix without double counting.
        revealedPrefixCount += 1
        guard !revealsBeyondGap.isEmpty else { return }
        if revealsBeyondGap.count == count - revealedPrefixCount {
            // The last gap closed. Drop the entire suffix, even if a copy shares its set.
            revealedPrefixCount = count
            revealsBeyondGap = []
            return
        }
        while revealsBeyondGap.remove(revealedPrefixCount) != nil {
            revealedPrefixCount += 1
        }
    }

    /// Re-test the same card without erasing prior reveal events or private round work.
    mutating func hideAnswer() { isAnswerVisible = false }

    /// Mark or unmark only after reveal. Marks do not measure knowledge or persist.
    mutating func togglePracticeMark() {
        guard isAnswerVisible else { return }
        if isCurrentMarked { markedIndices.remove(index) }
        else { markedIndices.insert(index) }
    }

    /// Create a fresh hidden-answer round from marked cards in original order.
    /// Return nil when none are marked. The current round is not modified.
    func markedRound() -> NotebookReviewSession? {
        NotebookReviewSession(cards: markedIndices.sorted().map { cards[$0] }, mode: mode, direction: direction)
    }

    /// Repeat this exact snapshot in its current order, clearing all transient round state.
    func restartedRound() -> NotebookReviewSession {
        // Every live session owns a nonempty card snapshot.
        NotebookReviewSession(cards: cards, mode: mode, direction: direction)!
    }

    /// Shuffle this round only, then reset position, answer visibility and marks.
    /// The new order can equal the old order. The current round is not modified.
    func shuffledRound() -> NotebookReviewSession {
        var generator = SystemRandomNumberGenerator()
        return shuffledRound(using: &generator)
    }

    /// Use an explicit generator to verify permutations without fixing production randomness.
    func shuffledRound<R: RandomNumberGenerator>(using generator: inout R) -> NotebookReviewSession {
        // A permutation of this nonempty snapshot remains nonempty.
        NotebookReviewSession(cards: cards.shuffled(using: &generator), mode: mode, direction: direction)!
    }

    /// Explicitly revisit the earliest coverage gap without revealing it or changing the deck.
    mutating func goToFirstUnrevealed() {
        guard let target = firstUnrevealedIndex, target != index else { return }
        index = target
        isAnswerVisible = false
    }

    /// Move within the snapshot and hide the new answer. At a boundary, keep the current state.
    mutating func next() {
        guard hasNext else { return }
        index += 1
        isAnswerVisible = false
    }

    mutating func previous() {
        guard hasPrevious else { return }
        index -= 1
        isAnswerVisible = false
    }
}
