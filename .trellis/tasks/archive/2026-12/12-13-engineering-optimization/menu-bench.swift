import Foundation

@main enum Bench {
    static func title(_ entry: SavedAnalysis, _ variant: Int) -> String {
        let source = entry.source
        let date = "2026-12-13"
        if variant == 3 { return NotebookMenuSelection.previewTitle(for: entry, dateLabel: date) }
        let bounded = variant == 0 ? String(String.UnicodeScalarView(source.unicodeScalars.prefix(1024)))
            : String(source.unicodeScalars.prefix(1024))
        if variant < 2 {
            let preview = bounded.prefix(55).split(whereSeparator: \.isWhitespace).joined(separator: " ")
            return preview.isEmpty ? date : date + " · " + preview
        }
        var preview = ""
        var space = false
        for c in bounded.prefix(55) {
            if c.isWhitespace { space = !preview.isEmpty; continue }
            if space { preview.append(" "); space = false }
            preview.append(c)
        }
        return preview.isEmpty ? date : date + " · " + preview
    }
    static func sample(_ source: String) -> SavedAnalysis {
        SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 1), source: source, analysis: Analysis(translation: "译", expressions: []))
    }
    static func main() {
        let seeds = ["", "a","\u{301}", "\r\n", " ", "\u{A0}", "🇨🇳", "👩‍💻", "e\u{301}", "\u{2028}", "\u{200D}", "中文", "\u{0}"]
        var n = 0
        for a in seeds {
            for b in seeds {
                for count in [1,54,55,56,1023,1024,1025] {
                    let e = sample(String(repeating:a,count:count)+b+"  \t final")
                    let expected = title(e,0)
                    for k in 1...3 { precondition(title(e,k).utf8.elementsEqual(expected.utf8)) }
                    n += 1
                }
            }
        }
        print(n, "matched")
        for s in ["A little phrase", String(repeating:"Read this sentence. ",count:20),
                  String(repeating:"cafe\u{301}  你好 \t 👩‍💻 ",count:100),
                  String(repeating:"longer text ",count:1000), "a"+String(repeating:"\u{301}",count:20000)] {
            let e = sample(s)
            var times = Array(repeating:[Double](), count:4)
            for round in 0...3 {
                for j in 0...3 {
                    let k = round % 2 == 0 ? j : 3-j
                    var total = 0
                    let start = ProcessInfo.processInfo.systemUptime
                    for _ in 0..<1000 { total += title(e,k).utf8.count }
                    let elapsed = ProcessInfo.processInfo.systemUptime-start
                    precondition(total == 1000 * title(e,0).utf8.count)
                    if round != 0 { times[k].append(elapsed*1000) }
                }
            }
            print(s.utf8.count, times.map { String(format:"%.2f",$0.sorted()[1]) })
        }
    }
}
