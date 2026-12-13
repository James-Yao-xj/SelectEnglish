import Foundation

let whitespace = CharacterSet.whitespacesAndNewlines
let nonBlank = whitespace.inverted
var checked = 0
var scalarDiff = 0
var rangeDiff = 0
var blanks = [String]()
func compare(_ value: String) {
    let expected = !value.trimmingCharacters(in: whitespace).isEmpty
    let byRange = value.rangeOfCharacter(from: nonBlank) != nil
    let byScalar = value.unicodeScalars.contains { !whitespace.contains($0) }
    if expected != byRange { rangeDiff += 1 }
    if expected != byScalar { scalarDiff += 1 }
    checked += 1
}
for number in 0...0x10FFFF {
    guard let scalar = UnicodeScalar(number) else { continue }
    if whitespace.contains(scalar) { blanks.append(String(scalar)) }
    compare(String(scalar))
}
for a in blanks {
    for b in blanks {
        for middle in ["", "\r\n", "\u{0}", "\u{301}", "\u{200D}", "🇨🇳", "中文", "a", "a\u{301}", "\u{FEFF}", "\u{FE0F}", "\u{200B}", "\u{1D165}"] {
            compare(a + middle + b)
        }
    }
}
print("inputs",checked,"scalarDiff",scalarDiff,"rangeDiff",rangeDiff,"blankCount",blanks.count)
for value in ["", String(repeating: " \r\n\u{200B}", count: 500), "e" + String(repeating: "\u{301}", count: 10000)] {
    for kind in 0...2 {
        var count = 0
        let start = ProcessInfo.processInfo.systemUptime
        for _ in 0..<1000 {
            let found: Bool
            switch kind {
            case 0: found = !value.trimmingCharacters(in: whitespace).isEmpty
            case 1: found = value.rangeOfCharacter(from: nonBlank) != nil
            default: found = value.unicodeScalars.contains { !whitespace.contains($0) }
            }
            if found { count += 1 }
        }
        print(value.utf8.count, kind, count, (ProcessInfo.processInfo.systemUptime - start) * 1000)
    }
}
