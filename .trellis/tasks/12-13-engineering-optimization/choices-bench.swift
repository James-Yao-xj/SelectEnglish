import Foundation

struct Choice: Decodable {
    struct Message: Decodable { let content: String }
    let message: Message
}
struct Original: Decodable { let choices: [Choice] }
struct Candidate: Decodable {
    let firstContent: String?
    enum CodingKeys: CodingKey { case choices }
    init(from decoder: Decoder) throws {
        let envelope = try decoder.container(keyedBy: CodingKeys.self)
        var choices = try envelope.nestedUnkeyedContainer(forKey: .choices)
        firstContent = choices.isAtEnd ? nil : try choices.decode(Choice.self).message.content
        while !choices.isAtEnd {
            if choices.currentIndex.isMultiple(of: 128) { try Task.checkCancellation() }
            _ = try choices.decode(Choice.self)
        }
    }
}
@main enum Bench {
    static func main() throws {
        let old = CommandLine.arguments[1] == "old"
        let count = Int(CommandLine.arguments[2])!
        let content = String(repeating: "a", count: 80)
        let record = Data(("{\"message\":{\"content\":\"" + content + "\"}}").utf8)
        var data = Data("{\"choices\":[".utf8)
        data.reserveCapacity(record.count * count + count + 20)
        for i in 0..<count {
            if i > 0 { data.append(44) }
            data.append(record)
        }
        data.append(contentsOf: "]}".utf8)
        precondition(data.count <= 8*1024*1024)
        let iterations = count == 1 ? 10000 : 1
        var times = [Double]()
        for _ in 0..<5 {
            let start = ProcessInfo.processInfo.systemUptime
            for _ in 0..<iterations {
                let decoder = JSONDecoder()
                let result = old ? try decoder.decode(Original.self, from: data).choices.first?.message.content
                                 : try decoder.decode(Candidate.self, from: data).firstContent
                precondition(result == content)
            }
            times.append((ProcessInfo.processInfo.systemUptime - start)*1000)
        }
        print(old,count,data.count,iterations,String(format:"%.3f",times.sorted()[2]))
    }
}
