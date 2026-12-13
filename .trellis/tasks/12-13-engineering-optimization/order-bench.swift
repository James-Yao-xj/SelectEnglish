import Foundation

@main enum OrderBench {
    typealias Record = SavedAnalysis
    static func sorted(_ input: [Record], _ newest: Bool, _ variant: Int) -> [Record] {
        switch variant {
        case 0:
            return input.enumerated().sorted {
                if $0.element.createdAt == $1.element.createdAt { return $0.offset < $1.offset }
                return newest ? $0.element.createdAt > $1.element.createdAt : $0.element.createdAt < $1.element.createdAt
            }.map(\.element)
        case 1:
            return input.sorted { newest ? $0.createdAt > $1.createdAt : $0.createdAt < $1.createdAt }
        case 2:
            return input.indices.sorted {
                let a = input[$0].createdAt, b = input[$1].createdAt
                if a == b { return $0 < $1 }
                return newest ? a > b : a < b
            }.map { input[$0] }
        case 3:
            return input.indices.map { ($0, input[$0].createdAt) }.sorted {
                if $0.1 == $1.1 { return $0.0 < $1.0 }
                return newest ? $0.1 > $1.1 : $0.1 < $1.1
            }.map { input[$0.0] }
        default:
            return NotebookSearch.ordered(input, by: newest ? .newestFirst : .oldestFirst)
        }
    }
    static func main() {
        let analysis = Analysis(translation: "译文", expressions: [], vocabulary: [.init(word: "test", partOfSpeech: "n", meaning: "测试")])
        let repeatID = UUID()
        for n in [5000, 20000] {
            for kind in 0..<4 {
                var dates = Array(0..<n)
                if kind == 1 { dates.reverse() }
                if kind == 2 { for i in stride(from: 44, to: n, by: 100) { dates.swapAt(i, i-24) } }
                if kind == 3 {
                    var state: UInt64 = 19
                    for i in (1..<n).reversed() {
                        state = state &* 6364136223846793005 &+ 1
                        dates.swapAt(i, Int(state % UInt64(i+1)))
                    }
                }
                let entries = dates.enumerated().map { i, d in
                    Record(id: i % 7 == 0 ? repeatID : UUID(), createdAt: Date(timeIntervalSince1970: Double(d/3) + 0.125),
                           source: "Sample \(i) cafe\u{301} 😀", analysis: analysis)
                }
                for newest in [false,true] {
                    let original = sorted(entries, newest, 0)
                    var times = Array(repeating: [Double](), count: 5)
                    for round in 0...3 {
                        for j in 0...4 {
                            let variant = round % 2 == 0 ? j : 4-j
                            let start = ProcessInfo.processInfo.systemUptime
                            let result = sorted(entries, newest, variant)
                            let ms = (ProcessInfo.processInfo.systemUptime - start) * 1000
                            precondition(original.count == result.count && zip(original,result).allSatisfy {
                                $0.id == $1.id && $0.source.utf8.elementsEqual($1.source.utf8) && $0.createdAt == $1.createdAt
                            })
                            if round > 0 { times[variant].append(ms) }
                        }
                    }
                    print(n,kind,newest,times.map { String(format: "%.2f", $0.sorted()[1]) }.joined(separator:" "))
                }
            }
        }
    }
}
