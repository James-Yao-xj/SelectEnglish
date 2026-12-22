import Foundation
let words = ["oak","sky","birch","elm","river","willow","ash","cloud"]
let source = words.joined(separator:" ") + " company’s"
for mask in 0..<256 {
    let items = words.enumerated().map { i,w in Analysis.Vocabulary(word: mask & (1<<i) == 0 ? "company" : w, partOfSpeech:"noun", meaning:"义") }
    let result = Analysis(translation:"译", expressions:[], vocabulary:items, sentenceExplanation:"句")
    let filtered = try? result.validated(source:source)
    if mask == 0 { precondition(filtered == nil) }
    else {
        precondition(filtered?.vocabulary == items.filter { $0.word != "company" })
        precondition(filtered?.translation == "译" && filtered?.sentenceExplanation == "句")
    }
}
let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try FileManager.default.createDirectory(at:directory, withIntermediateDirectories:false)
defer { try? FileManager.default.removeItem(at:directory) }
let url = directory.appendingPathComponent("fixture.json")
let a = Analysis(translation:"同一结果",expressions:[],vocabulary:[],sentenceExplanation:"句")
let store = NotebookStore(file:url)
for i in 0..<1000 {
    let added = try store.save(source:source,analysis:a)
    precondition(added == (i == 0))
}
let reopened = NotebookStore(file:url)
precondition(reopened.entries.count == 1)
let entry = reopened.entries[0]
try reopened.delete(confirmed:entry,selectedID:entry.id)
let added = try reopened.save(source:source,analysis:a)
precondition(added && reopened.entries.count == 1 && reopened.entries[0].id != entry.id)
print("256 vocabulary subsets, 1000 identical saves, reopen/delete/re-add passed")
