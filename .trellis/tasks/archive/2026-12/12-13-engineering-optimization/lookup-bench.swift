import Foundation

@main enum Lookup {
    static func main() {
        let analysis = Analysis(translation: "合成", expressions: [])
        for n in [5000,20000] {
            let entries = (0..<n).map { SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: Double($0)),
                source: "Synthetic \($0)", analysis: analysis) }
            for i in [0,n/2,n-1] {
                let id = entries[i].id
                for hint in [nil, i, nil, i] {
                    let start = ProcessInfo.processInfo.systemUptime
                    for _ in 0..<100 {
                        let selected: SavedAnalysis?
                        if let hint, entries.indices.contains(hint), entries[hint].id == id { selected = entries[hint] }
                        else { selected = entries.first { $0.id == id } }
                        precondition(selected?.id == id)
                    }
                    print(n,i,hint != nil,String(format:"%.3f",(ProcessInfo.processInfo.systemUptime-start)*1000))
                }
            }
        }
    }
}
