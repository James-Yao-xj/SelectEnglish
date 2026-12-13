import Foundation

private final class Owner {
    var session: NotebookReviewSession?
    func edit(_ value: String, id: UUID, index: Int, copy: Bool) -> Bool {
        if copy {
            guard var current = session, current.setRecallDraft(value, forRound: id, cardIndex: index) else { return false }
            session = current
            return true
        }
        return session?.setRecallDraft(value, forRound: id, cardIndex: index) == true
    }
}

@main enum Bench {
    static func main() {
        let words = (0..<20).map { Analysis.Vocabulary(word: "word\($0)", partOfSpeech: "noun", meaning: "释义") }
        let phrases = (0..<5).map { Analysis.Expression(phrase: "phrase\($0)", meaning: "释义", usage: "practice", example: "example") }
        let full = Analysis(translation: "译文", expressions: phrases, vocabulary: words)
        let entries = (0..<2000).map { SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: Double($0)),
            source: "Synthetic sentence \($0)", analysis: full) }
        for n in [500, 2000] {
            let values = (0..<n).map { "Synthetic draft \($0) cafe\u{301} 😀" }
            for copy in [true, false, false, true] {
                let owner = Owner()
                precondition(!owner.edit("no round", id: UUID(), index: 0, copy: copy))
                owner.session = NotebookReviewSession(entries: Array(entries.prefix(n)))
                let id = owner.session!.roundID
                precondition(!owner.edit("wrong round", id: UUID(), index: 0, copy: copy))
                precondition(!owner.edit("wrong position", id: id, index: 1, copy: copy))
                precondition(owner.session!.currentRecallDraft.isEmpty)
                let start = ProcessInfo.processInfo.systemUptime
                for index in 0..<n {
                    precondition(owner.edit(values[index], id: id, index: index, copy: copy))
                    owner.session?.next()
                }
                let ms = (ProcessInfo.processInfo.systemUptime - start) * 1000
                precondition(owner.session?.revealedCount == 0)
                for index in (0..<n).reversed() {
                    precondition(owner.session!.currentRecallDraft.utf8.elementsEqual(values[index].utf8))
                    owner.session?.previous()
                }
                print("draft", n, copy ? "copy" : "direct", String(format: "%.3f ms", ms))
            }
        }
        for mode in [NotebookReviewSession.Mode.vocabulary, .expressions] {
            for _ in 0..<3 {
                let start = ProcessInfo.processInfo.systemUptime
                let session = NotebookReviewSession(entries: entries, mode: mode)!
                let ms = (ProcessInfo.processInfo.systemUptime - start) * 1000
                precondition(session.count == (mode == .vocabulary ? 40000 : 10000))
                print(mode, session.count, String(format: "%.3f ms", ms))
            }
        }
    }
}
