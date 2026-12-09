import Foundation
let args = CommandLine.arguments
let folder = URL(fileURLWithPath: args[1], isDirectory: true)
let label = args[2]
let coordinated = args[3] == "coordinated"
let file = folder.appendingPathComponent("notebook")
let snapshot = try Data(contentsOf: file)
try Data().write(to: folder.appendingPathComponent("ready-" + label))
var outcome = "UNSET"
let operation: (URL) -> Void = { target in
    do {
        guard try Data(contentsOf: target) == snapshot else { outcome = "CONFLICT"; return }
        try Data().write(to: folder.appendingPathComponent("entered-" + label))
        if label == "A" {
            let deadline = ProcessInfo.processInfo.systemUptime + 5
            while !FileManager.default.fileExists(atPath: folder.appendingPathComponent("release-A").path) {
                guard ProcessInfo.processInfo.systemUptime < deadline else { outcome = "TIMEOUT"; return }
                Thread.sleep(forTimeInterval: 0.005)
            }
        }
        try Data(label.utf8).write(to: target, options: .atomic)
        outcome = "SAVED"
    } catch { outcome = "FAILED" }
}
if coordinated {
    var failure: NSError?
    NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: file, options: [], error: &failure, byAccessor: operation)
    if failure != nil { outcome = "COORDINATION-FAILED" }
} else { operation(file) }
print(outcome)
