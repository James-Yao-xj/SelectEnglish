import Foundation

/// One clipboard item with all original byte representations.
struct SelectionPasteboardItem: Equatable {
    let representations: [String: Data]
}

/// Fake clipboard; no native clipboard is created or read by this suite.
@MainActor final class FakePasteboard: SelectionPasteboard {
    private var version = 0
    var onVersionRead: (() -> Void)?
    var changeCount: Int {
        let observed = version
        onVersionRead?()
        return observed
    }
    var items: [SelectionPasteboardItem]
    var backupFails = false
    var onPrepare: (() -> Void)?
    var afterInitialClear: (() -> Void)?
    var afterRestoreClear: (() -> Void)?
    var writeFails = false
    var writes = 0
    var clearCalls = 0
    var onRead: (() -> Void)?
    init(_ items: [SelectionPasteboardItem]) { self.items = items }
    func snapshot() throws -> [SelectionPasteboardItem] {
        if backupFails { throw ClipboardSelectionError.backupUnavailable }
        let saved = items
        onPrepare?()
        return saved
    }
    func clear() -> Int {
        clearCalls += 1
        items = []
        version += 1
        let cleared = version
        if clearCalls == 1 { afterInitialClear?() }
        if clearCalls == 2 { afterRestoreClear?() }
        return cleared
    }
    func string() -> String? {
        let data = items.first?.representations["public.utf8-plain-text"]
        onRead?()
        return data.flatMap { String(data: $0, encoding: .utf8) }
    }
    func writeBackup(_ saved: [SelectionPasteboardItem]) throws {
        writes += 1
        if writeFails { throw ClipboardSelectionError.restoreFailed }
        if !saved.isEmpty { items = saved; version += 1 }
    }
    func copy(_ text: String) {
        items = [SelectionPasteboardItem(representations: ["public.utf8-plain-text": Data(text.utf8)])]
        version += 1
    }
}

@main struct ClipboardChecks {
    @MainActor static func main() async throws {
        let original = [SelectionPasteboardItem(representations: ["public.utf8-plain-text": Data("stale secret".utf8), "custom.binary": Data([0, 255, 1])]), SelectionPasteboardItem(representations: ["public.rtf": Data([5, 6])])]
        func check(_ value: Bool, _ label: String) { precondition(value, label) }
        let board = FakePasteboard(original)
        let text = try await ClipboardSelectionTransaction.run(pasteboard: board, wait: {}, isCurrent: { true }, performCopy: { board.copy(" \n fresh \t") })
        check(text == " \n fresh \t" && board.items == original, "fresh copy and all item/type bytes roundtrip")

        for payload in ["", "  \n", String(repeating: "x", count: 20_001), " " + String(repeating: "x", count: 20_000),
                        String(repeating: "😀", count: 10_001), "e" + String(repeating: "\u{301}", count: 20_000)] {
            let fake = FakePasteboard(original)
            do {
                _ = try await ClipboardSelectionTransaction.run(pasteboard: fake, wait: {}, isCurrent: { true }, performCopy: { fake.copy(payload) })
                preconditionFailure("invalid text accepted")
            } catch {}
            check(fake.items == original, "failed copied text restores backup")
        }
        // Byte checks detect normalization that canonical String equality would hide.
        for payload in [String(repeating: "😀", count: 10_000), "e" + String(repeating: "\u{301}", count: 19_999)] {
            let fake = FakePasteboard(original)
            let result = try await ClipboardSelectionTransaction.run(pasteboard: fake, wait: {}, isCurrent: { true }, performCopy: { fake.copy(payload) })
            check(Array(result.utf8) == Array(payload.utf8) && fake.items == original,
                  "exact UTF-16 boundary returns unchanged text and restores the clipboard backup")
        }
        let preparing = FakePasteboard(original)
        preparing.onPrepare = { [weak preparing] in preparing?.copy("later") }
        do {
            _ = try await ClipboardSelectionTransaction.run(pasteboard: preparing, isCurrent: { true },
                performCopy: { preconditionFailure("prepared stale backup sent copy") })
            preconditionFailure("changed snapshot accepted")
        } catch ClipboardSelectionError.changed {}
        check(preparing.clearCalls == 0 && preparing.string() == "later", "new copy during preparation wins before mutation")

        let beforeCopy = FakePasteboard(original)
        beforeCopy.afterInitialClear = { [weak beforeCopy] in beforeCopy?.copy("later") }
        do {
            _ = try await ClipboardSelectionTransaction.run(pasteboard: beforeCopy, isCurrent: { true },
                performCopy: { preconditionFailure("copy sent over a newer version") })
            preconditionFailure("pre-command change accepted")
        } catch ClipboardSelectionError.changed {}
        check(beforeCopy.string() == "later" && beforeCopy.writes == 0, "new version after initial clear wins")

        for payload in ["fresh", ""] {
            let interrupted = FakePasteboard(original)
            interrupted.afterRestoreClear = { [weak interrupted] in interrupted?.copy("later") }
            do {
                _ = try await ClipboardSelectionTransaction.run(pasteboard: interrupted, isCurrent: { true },
                    performCopy: { interrupted.copy(payload) })
                preconditionFailure("restore race accepted")
            } catch ClipboardSelectionError.changed {}
            check(interrupted.writes == 0 && interrupted.string() == "later", "later copy wins before backup write")

            let failed = FakePasteboard(original)
            failed.writeFails = true
            do {
                _ = try await ClipboardSelectionTransaction.run(pasteboard: failed, isCurrent: { true },
                    performCopy: { failed.copy(payload) })
                preconditionFailure("failed write accepted")
            } catch ClipboardSelectionError.restoreFailed {}
            check(failed.writes == 1 && failed.clearCalls == 2, "failed restore never retries")
        }
        let empty = FakePasteboard([])
        let fresh = try await ClipboardSelectionTransaction.run(pasteboard: empty, isCurrent: { true },
            performCopy: { empty.copy("fresh") })
        check(fresh == "fresh" && empty.items.isEmpty, "originally empty clipboard stays empty")

        let validationFailure = FakePasteboard(original)
        var validations = 0
        var copyRequested = false
        do {
            _ = try await ClipboardSelectionTransaction.run(pasteboard: validationFailure, isCurrent: { true }, validateSource: {
                validations += 1
                await Task.yield()
                if validations == 2 { throw CancellationError() }
            }, performCopy: { copyRequested = true })
            preconditionFailure("window change after backup accepted")
        } catch { check(error is CancellationError, "async source mismatch propagates cancellation") }
        check(validations == 2 && validationFailure.clearCalls == 0 && !copyRequested, "source validation after backup fails before clipboard mutation")
        let changedDuringValidation = FakePasteboard(original)
        validations = 0
        do {
            _ = try await ClipboardSelectionTransaction.run(pasteboard: changedDuringValidation, isCurrent: { true }, validateSource: {
                validations += 1
                await Task.yield()
                if validations == 3 { changedDuringValidation.copy("external newer copy") }
            }, performCopy: { changedDuringValidation.copy("selected") })
            preconditionFailure("concurrent copy during async validation accepted")
        } catch {}
        check(changedDuringValidation.string() == "external newer copy", "version is checked again after await; newer copy is never restored over")
        let cancelledValidation = FakePasteboard(original)
        var stillCurrent = true
        do {
            _ = try await ClipboardSelectionTransaction.run(pasteboard: cancelledValidation, isCurrent: { stillCurrent }, validateSource: {
                await Task.yield()
                stillCurrent = false
            }, performCopy: { preconditionFailure("cancelled validation sent Copy") })
            preconditionFailure("source cancellation after await accepted")
        } catch {}
        check(cancelledValidation.clearCalls == 0, "lightweight source is checked after asynchronous validation")
        let noWrite = FakePasteboard(original)
        do {
            _ = try await ClipboardSelectionTransaction.run(pasteboard: noWrite, attempts: 2, wait: {}, isCurrent: { true }, performCopy: {})
            preconditionFailure("stale text accepted")
        } catch {}
        check(noWrite.items == original, "timeout restores without stale result")

        let backupFailure = FakePasteboard(original)
        backupFailure.backupFails = true
        var commandSent = false
        do {
            _ = try await ClipboardSelectionTransaction.run(pasteboard: backupFailure, isCurrent: { true }, performCopy: { commandSent = true })
            preconditionFailure("backup failure ignored")
        } catch {}
        check(!commandSent && backupFailure.clearCalls == 0, "incomplete backup aborts before mutation")

        let failedCommand = FakePasteboard(original)
        do {
            _ = try await ClipboardSelectionTransaction.run(pasteboard: failedCommand, isCurrent: { true }, performCopy: { throw ClipboardSelectionError.noText })
            preconditionFailure("failed command accepted")
        } catch {}
        check(failedCommand.items == original, "command error restores empty transaction")

        let cancelled = FakePasteboard(original)
        var current = true
        do {
            _ = try await ClipboardSelectionTransaction.run(pasteboard: cancelled, wait: { current = false }, isCurrent: { current }, performCopy: {})
            preconditionFailure("cancel ignored")
        } catch is CancellationError {} catch { throw error }
        check(cancelled.items == original, "generation cancellation restores")

        let taskCancelled = FakePasteboard(original)
        let task = Task { @MainActor in
            try await ClipboardSelectionTransaction.run(pasteboard: taskCancelled, wait: {
                withUnsafeCurrentTask { $0?.cancel() }
                try Task.checkCancellation()
            }, isCurrent: { true }, performCopy: {})
        }
        do { _ = try await task.value; preconditionFailure("task cancellation ignored") }
        catch is CancellationError {} catch { throw error }
        check(taskCancelled.items == original, "task cancellation restores")

        let betweenCommandAndPoll = FakePasteboard(original)
        do {
            _ = try await ClipboardSelectionTransaction.run(pasteboard: betweenCommandAndPoll, wait: {}, isCurrent: { true }, performCopy: {
                betweenCommandAndPoll.copy("browser selection")
                betweenCommandAndPoll.onVersionRead = {
                    betweenCommandAndPoll.onVersionRead = nil
                    betweenCommandAndPoll.copy("later user copy")
                }
            })
            preconditionFailure("newer version after observed Copy accepted")
        } catch ClipboardSelectionError.changed {} catch { throw error }
        check(betweenCommandAndPoll.string() == "later user copy", "later version before polling is preserved")

        let concurrent = FakePasteboard(original)
        concurrent.onRead = { concurrent.copy("user newer copy") }
        do {
            _ = try await ClipboardSelectionTransaction.run(pasteboard: concurrent, wait: {}, isCurrent: { true }, performCopy: { concurrent.copy("selected") })
            preconditionFailure("concurrent change accepted")
        } catch {}
        concurrent.onRead = nil
        check(concurrent.string() == "user newer copy", "concurrent copy during read wins")

        let cancelledWithCopy = FakePasteboard(original)
        var active = true
        do {
            _ = try await ClipboardSelectionTransaction.run(pasteboard: cancelledWithCopy, wait: {
                cancelledWithCopy.copy("user copy during cancellation")
                active = false
            }, isCurrent: { active }, performCopy: {})
            preconditionFailure("cancel ignored")
        } catch {}
        check(cancelledWithCopy.string() == "user copy during cancellation", "cancel does not overwrite concurrent copy")
        print("PASS: clipboard fresh copy, lossless backup, failures, bounds, cancellation and concurrent-copy preservation")
    }
}
