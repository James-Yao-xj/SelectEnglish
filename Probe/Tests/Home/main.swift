var reading = HomeReading()
let examples = HomeReading.examples
precondition(Set(examples.map(\.sentence)).count == examples.count && examples.count > 1)
for section in HomeReading.Section.allCases {
    reading.section = section
    for (position, sample) in examples.enumerated() {
        precondition(reading.index == position && reading.section == section)
        precondition(!sample.word.isEmpty && !sample.phrase.isEmpty)
        precondition(!sample.meaning.isEmpty && !sample.translation.isEmpty && !sample.usage.isEmpty)
        switch section {
        case .word: precondition(reading.explanation.hasPrefix(sample.word))
        case .sentence: precondition(reading.explanation == sample.translation)
        case .phrase: precondition(reading.explanation.hasPrefix(sample.phrase))
        }
        reading.turn(forward: true)
    }
    precondition(reading.index == 0)
    for position in examples.indices.reversed() {
        reading.turn(forward: false)
        precondition(reading.index == position && reading.section == section)
    }
}
print("Home: local examples, explanations and two-way wraparound passed")

for bits in 0..<16 {
    let status = HomeCaptureStatus(access: bits & 1 != 0, input: bits & 2 != 0,
                                   pressure: bits & 4 != 0, shortcut: bits & 8 != 0)
    let expected = !status.access ? "辅助功能" : !status.input ? "输入监控" :
                   !status.pressure ? "重新启动监听" : "快捷键"
    if let advice = status.advice {
        precondition(bits != 15 && advice.contains(expected))
    } else {
        precondition(bits == 15)
    }
}
print("Home: 16 permission and trigger combinations passed")
