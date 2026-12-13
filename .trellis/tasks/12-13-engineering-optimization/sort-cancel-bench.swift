import Foundation

// Pre-batch-24 compact-key sort, kept here so the benchmark is self-contained.
private enum OriginalSearch {
    typealias Order = NotebookSearch.Order
    static func ordered(_ entries: [SavedAnalysis], by order: Order) -> [SavedAnalysis] {
        guard order != .savedOrder else { return entries }
        // Move only the sort keys during comparisons and materialize each record once.
        var keys = entries.indices.map { (index: $0, date: entries[$0].createdAt) }
        keys.sort { left, right in
            if left.date == right.date { return left.index < right.index }
            return order == .newestFirst ? left.date > right.date : left.date < right.date
        }
        return keys.map { entries[$0.index] }
    }
}

@main enum Bench {
    static func main() {
        let a = Analysis(translation: "译", expressions: [])
        for n in [200, 5000, 20000, 50000] {
            for mixed in [false,true] {
                var seed: UInt64 = 17
                let values = (0..<n).map { i -> SavedAnalysis in
                    seed = seed &* 6364136223846793005 &+ 1
                    let day = mixed ? Int(seed % UInt64(n/3)) : i/3
                    return SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: Double(day)), source: "value \(i) e\u{301}", analysis: a)
                }
                let expected = OriginalSearch.ordered(values, by: .oldestFirst).map(\.id)
                var times = [[Double]](repeating: [], count: 3)
                for i in 0..<5 {
                    for j in 0..<3 {
                        let k = i%2 == 0 ? j : 2-j
                        let token = NotebookSearchRequest()
                        var polls = 0
                        let start = ProcessInfo.processInfo.systemUptime
                        let result: [SavedAnalysis]
                        switch k {
                        case 0: result = OriginalSearch.ordered(values, by: .oldestFirst)
                        case 1: result = NotebookSearch.ordered(values, by: .oldestFirst) { token.isValid }
                        default: result = NotebookSearch.ordered(values, by: .oldestFirst) {
                            polls += 1
                            return mixed && polls <= (n+1023)/1024
                        }
                        }
                        times[k].append((ProcessInfo.processInfo.systemUptime-start)*1000)
                        if k == 2 { precondition(result.isEmpty) }
                        else { precondition(result.map(\.id) == expected) }
                    }
                }
                print(n, mixed, times.map { String(format: "%.3f", $0.sorted()[2]) })
            }
        }
    }
}
