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
