import Foundation

@main enum Bench {
    static func main() {
        let limit = SelectedTextLimit.maximumUTF16Units
        func baseline(_ text: String) -> Bool {
            !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && text.utf16.count <= limit
        }
        func limited(_ text: String) -> Bool {
            let units = text.utf16
            return units.index(units.startIndex, offsetBy: limit + 1, limitedBy: units.endIndex) == nil
                && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        func screen(_ text: String) -> Bool {
            text.utf8.count <= 3 * limit && baseline(text)
        }
        let cases = [("small","  sample 😀 ",10000), ("exact",String(repeating:"测", count:limit),100),
                     ("emoji",String(repeating:"😀",count:500000),5),
                     ("spaces",String(repeating:" ",count:2000000),5),
                     ("padded",String(repeating:"\u{2003}",count:500000)+"X",5)]
        for (name,text,n) in cases {
            let expected = baseline(text)
            for fn in [baseline,limited,screen,SpeechPlayback.canPlay] {
                var samples = [Double]()
                for _ in 0..<5 {
                    let start = ProcessInfo.processInfo.systemUptime
                    for _ in 0..<n { precondition(fn(text) == expected) }
                    samples.append((ProcessInfo.processInfo.systemUptime-start)*1000)
                }
                print(name,n,samples.sorted()[2])
            }
        }
    }
}
