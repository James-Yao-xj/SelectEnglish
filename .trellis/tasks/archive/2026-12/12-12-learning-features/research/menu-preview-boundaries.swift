import Foundation
let sources = ["LF": "one\ntwo", "CRLF": "one\r\ntwo", "CR": "one\rtwo", "tab": "one\ttwo", "Unicode": "one\u{2028}two\u{2029}three"]
for name in sources.keys.sorted() {
    let old = sources[name]!.prefix(55).replacingOccurrences(of: "\n", with: " ")
    print(name, "retains line/tab:", old.contains { $0.isNewline || $0 == "\t" })
}
let longCluster = "a" + String(repeating: "\u{301}", count: 4_096)
print("Long-cluster source graphemes:", longCluster.count, "old preview UTF16 units:", longCluster.prefix(55).utf16.count)
