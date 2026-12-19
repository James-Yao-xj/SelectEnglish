/// Public examples only. Page changes keep the reader's choice of lesson.
struct HomeReading {
    enum Section: String, CaseIterable {
        case word = "生词", sentence = "整句解释", phrase = "固定表达"
    }

    struct Example {
        let start: String
        let word: String
        let middle: String
        let phrase: String
        let end: String
        let meaning: String
        let translation: String
        let usage: String

        var sentence: String { start + word + middle + phrase + end }
    }

    static let examples = [
        Example(start: "A little ", word: "curiosity", middle: " can ", phrase: "open doors", end: ".",
                meaning: "名词    好奇心，求知欲", translation: "一点好奇心，就能为你打开新的大门。", usage: "带来新的机会"),
        Example(start: "Her ", word: "patience", middle: " finally ", phrase: "paid off", end: ".",
                meaning: "名词    耐心", translation: "她的耐心终于有了回报。", usage: "取得回报，收获成果"),
        Example(start: "A ", word: "setback", middle: " can ", phrase: "slow us down", end: ".",
                meaning: "名词    挫折，阻碍", translation: "挫折可能会放慢我们的脚步。", usage: "让我们慢下来"),
        Example(start: "A ", word: "vivid", middle: " story ", phrase: "stays with you", end: ".",
                meaning: "形容词    生动的，鲜明的", translation: "生动的故事让人久久难忘。", usage: "留在记忆里，令人难忘"),
        Example(start: "Small ", word: "habits", middle: " ", phrase: "add up", end: " over time.",
                meaning: "名词复数    习惯", translation: "小习惯日积月累，渐渐就有了影响。", usage: "逐渐累积，积少成多")
    ]

    private(set) var index = 0
    var section: Section = .word
    var example: Example { Self.examples[index] }
    var explanation: String {
        switch section {
        case .word: return example.word + "   /   " + example.meaning
        case .sentence: return example.translation
        case .phrase: return example.phrase + "   /   " + example.usage
        }
    }

    mutating func turn(forward: Bool) {
        let count = Self.examples.count
        index = (index + (forward ? 1 : count - 1)) % count
    }
}

/// A registered shortcut and a running event tap do not prove selection delivery.
struct HomeCaptureStatus: Equatable {
    var access = false
    var input = false
    var pressure = false
    var shortcut = false

    var advice: String? {
        if !access { return "请在系统设置中允许辅助功能，才能读取选文。" }
        if !input { return "重按需要输入监控权限。可先用菜单翻译选区。" }
        if !pressure { return "重按监听已停止，请在取词诊断中重新启动监听。" }
        if !shortcut { return "快捷键未注册，请使用菜单栏“译 → 翻译当前选区”。" }
        return nil
    }
}
