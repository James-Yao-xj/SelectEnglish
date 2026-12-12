import Foundation

// Synthetic paths only. Never read the user's application data.
let manager = FileManager.default
let root = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
let protected = root.appendingPathComponent("protected")
let outside = root.appendingPathComponent("outside")
try manager.createDirectory(at: protected.appendingPathComponent("child"), withIntermediateDirectories: true)
try manager.createDirectory(at: outside, withIntermediateDirectories: true)
defer { try? manager.removeItem(at: root) }
let privateFile = protected.appendingPathComponent("private.json")
try Data("[]".utf8).write(to: privateFile)
try manager.createSymbolicLink(at: outside.appendingPathComponent("link"), withDestinationURL: protected.appendingPathComponent("child"))
let source = URL(fileURLWithPath: outside.path + "/link/../private.json")
let lexicalFirst = source.standardizedFileURL.resolvingSymlinksInPath()
let resolveFirst = source.resolvingSymlinksInPath().standardizedFileURL
print("lexical-first sees protected:", lexicalFirst.pathComponents.starts(with: protected.pathComponents))
print("resolve-first sees protected:", resolveFirst.pathComponents.starts(with: protected.pathComponents))
print("raw open reaches synthetic protected file:", (try? Data(contentsOf: source)) == Data("[]".utf8))
