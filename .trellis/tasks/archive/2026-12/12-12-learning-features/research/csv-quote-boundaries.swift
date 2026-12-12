import Foundation

// Pure synthetic protocol strings. No app, source file or user resource is read.
let cases: [(String, String)] = [
    ("acute-after", "before\"\u{301},after"),
    ("variation-after", "before\"\u{FE0F},after"),
    ("joiner-after", "before\"\u{200D},after"),
    ("accent-before", "e\u{301}\",after"),
    ("quotes-and-accent", "\"\u{301}\"\",tail"),
    ("emoji-joiner", "😀\u{200D}\"\u{200D}😀"),
    ("grave-crlf", "\"\u{300}\r\nnext,\"tail"),
    ("ordinary", "\"a\",b\n\"c\"")
]
let values = cases.map { name, original in
    [name, original,
     original.replacingOccurrences(of: "\"", with: "\"\""),
     original.replacingOccurrences(of: "\"", with: "\"\"", options: .literal)]
}
FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject: values))
