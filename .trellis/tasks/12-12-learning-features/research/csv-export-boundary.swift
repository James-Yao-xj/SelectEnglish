import Foundation

@main struct CSVBoundaryProbe {
    static func main() {
        do {
            let entry = SavedAnalysis(id: UUID(), createdAt: Date(timeIntervalSince1970: 0),
                source: "before\"\u{301},after", analysis: Analysis(translation: "saved", expressions: []))
            let data = try NotebookCardExport.data(for: [entry], mode: .sentences, direction: .englishToMeaning)
            FileHandle.standardOutput.write(data)
        } catch { fputs("Synthetic CSV probe failed\n", stderr); exit(1) }
    }
}
