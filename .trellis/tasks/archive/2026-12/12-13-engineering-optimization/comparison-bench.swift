import Foundation

// Compile with a temporary copy of Analysis.swift exposing only comparisonForm.
@main enum ComparisonBench {
    static func main() {
        let mode = CommandLine.arguments[1]
        if mode == "diff" {
            let tokens = ["", " ", "\r", "\n", "\r\n", "\t", "\u{B}", "\u{C}", "\u{85}", "\u{A0}",
                          "\u{200B}", "\u{200D}", "\u{2028}", "\u{2029}", "\u{3000}", "\u{FEFF}",
                          "👩‍💻", "🇨🇳", "é", "e\u{301}", "\u{301}", "a", "中", "\0", "ß", "’", "C++", "...", ".NET"]
            var total = 0
            for x in tokens {
                for y in tokens {
                    for z in tokens {
                        let input = x+y+z
                        let reference = input.split(whereSeparator: { $0.isWhitespace }).joined(separator:" ").precomposedStringWithCanonicalMapping
                        precondition(Analysis.comparisonForm(input).utf8.elementsEqual(reference.utf8))
                        total += 1
                    }
                }
            }
            print(total, "matched")
            return
        }
        let samples = mode == "dense" ? [String(repeating: "a ", count: 250000)] :
            ["word", "A short phrase with punctuation.", "  A\r\n cafe\u{301}  and\u{A0}茶. 👋 ", String(repeating:"simple phrase\t", count: 100)]
        for source in samples {
            let n = mode == "dense" ? 1 : (source.utf8.count < 100 ? 10000 : 200)
            var times = [Double]()
            var checksum = 0
            for _ in 0..<5 {
                let start = ProcessInfo.processInfo.systemUptime
                for _ in 0..<n { checksum += Analysis.comparisonForm(source).utf8.count }
                times.append((ProcessInfo.processInfo.systemUptime-start)*1000)
            }
            print(source.utf8.count, n, checksum, String(format:"%.3f",times.sorted()[2]))
        }
    }
}
