import Foundation
import Darwin

/// Use only a private temporary directory supplied by the research harness.
@main struct LockWorker {
    static func main() throws {
        let args = CommandLine.arguments
        let folder = URL(fileURLWithPath: args[1], isDirectory: true)
        let label = args[2]
        let file = folder.appendingPathComponent("notebook")
        let snapshot = args[3] == "stale" ? Data("base".utf8) : try Data(contentsOf: file)
        // Keep the lock inode separate from the atomically replaced data inode.
        let descriptor = open(folder.appendingPathComponent("notebook.lock").path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno)!) }
        defer { close(descriptor) }
        let started = ProcessInfo.processInfo.systemUptime
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            let code = errno
            print("\(code == EWOULDBLOCK ? "BUSY" : "FAILED") errno=\(code) lockSeconds=\(ProcessInfo.processInfo.systemUptime - started)")
            return
        }
        guard try Data(contentsOf: file) == snapshot else { print("CONFLICT"); return }
        try Data(label.utf8).write(to: file, options: .atomic)
        if label == "A" {
            try Data().write(to: folder.appendingPathComponent("entered-A"))
            let deadline = ProcessInfo.processInfo.systemUptime + 5
            while !FileManager.default.fileExists(atPath: folder.appendingPathComponent("release-A").path) {
                guard ProcessInfo.processInfo.systemUptime < deadline else { throw AppFailure.timeout }
                Thread.sleep(forTimeInterval: 0.005)
            }
        }
        print("SAVED")
    }
    enum AppFailure: Error { case timeout }
}
