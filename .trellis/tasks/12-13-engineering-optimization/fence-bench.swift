import Foundation

@main enum FenceBench {
    static func original(_ content: String) throws -> Data {
        guard content.hasPrefix("```") else { return Data(content.utf8) }
        var lines = content.components(separatedBy: .newlines)
        guard lines.count >= 3, lines.last == "```" else { throw AppError.message("invalid") }
        lines.removeFirst()
        lines.removeLast()
        return Data(lines.joined(separator: "\n").utf8)
    }
    static func main() throws {
        let breaks = ["\n","\r","\r\n","\u{b}","\u{c}","\u{85}","\u{2028}","\u{2029}"]
        let body = "{\"field\":\"cafe\u{301} 😀\"}"
        if CommandLine.arguments.count == 1 {
            var cases = 0
            for start in breaks + [""] {
                for inside in breaks + ["","\r\n\n", "\u{301}"] {
                    for end in breaks + [""] {
                        for tail in ["```","\t```","``` extra",""] {
                            let value = "```json" + start + body + inside + "X" + end + tail
                            let old = try? original(value)
                            let new = try? AnalysisClient.jsonPayload(value)
                            precondition(old == new, "mismatch at case \(cases)")
                            cases += 1
                        }
                    }
                }
            }
            print("Equivalent payload bytes or rejection:", cases)
            return
        }
        let newline = breaks[Int(CommandLine.arguments[2])!]
        let value = "```json\n" + String(repeating: newline, count: 262144) + body + "\n```"
        let start = ProcessInfo.processInfo.systemUptime
        let data = try CommandLine.arguments[1] == "old" ? original(value) : AnalysisClient.jsonPayload(value)
        let ms = (ProcessInfo.processInfo.systemUptime - start) * 1000
        let decoded = try JSONDecoder().decode([String:String].self, from: data)
        precondition(decoded["field"] != nil)
        print(data.count, String(format: "%.2f ms", ms))
    }
}
