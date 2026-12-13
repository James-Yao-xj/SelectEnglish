import Foundation

@main enum Bench {
    static func main() {
        let count = Int(CommandLine.arguments[1])!
        let words = Array(repeating: Analysis.Vocabulary(word: "cafe\u{301}", partOfSpeech: "noun", meaning: "咖啡馆"), count: count)
        let expressions = Array(repeating: Analysis.Expression(phrase: "a cup of tea", meaning: "喜欢的事", usage: "口语", example: "It's my cup of tea.\r\n😀"), count: count)
        let model = Analysis(translation: "示例", expressions: expressions, vocabulary: words, sentenceExplanation: "解释")
        let loops = count > 8 ? 1 : 10000
        var times = [Double]()
        var size = 0
        for _ in 0..<5 {
            let start = ProcessInfo.processInfo.systemUptime
            for _ in 0..<loops { size += model.displayText.utf8.count }
            times.append((ProcessInfo.processInfo.systemUptime-start)*1000)
        }
        print("sample", count, loops, size, times.sorted()[2])
    }
}
