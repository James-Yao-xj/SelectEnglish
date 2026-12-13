# Explicit native backup import (in development)

## 1. Scope
Batch17 provides pure decode/preview; batch18 adds guarded store apply. Batch19 adds bounded protected file reads; batch20 adds cancellable preparation and explicit native preview/apply UI and must follow staged research contract. No automatic restore, overwrite, schema migration, AI/capture/credential access or real user files in background QA. Existing exported JSON is a recognized-field array, not raw source file/unknown-field preservation.

## 2. Signatures
- `NotebookImport.maximumBytes = 50 * 1024 * 1024` (inclusive50MiB).
- `decode(_ data: Data, checkCancellation: () throws -> Void = {}) throws -> [SavedAnalysis]`.
- `read(from:protectedDirectory:checkCancellation:) throws -> [SavedAnalysis]`: explicit local regular-file read; call on utility queue in the native app.
- `plan(incoming:existing:checkCancellation:) throws -> Plan`.
- `NotebookStore.applyImport(_ plan: NotebookImport.Plan) throws -> Int`: main-thread store ownership, additive one-commit mutation.
- Plan: readonly additions/duplicateCount/totalCount, `matchesExisting(_:) throws -> Bool`, private base fingerprint/initializer.
- Failure: tooLarge/invalidFormat/duplicateIdentifiers/conflictingIdentifiers/stalePreview/unreadableFile/notRegularFile/protectedLocation; fixed LocalizedError descriptions.

## 3. Contracts
Decode current array/default Date schema with unique UUIDs, no live validation/selection limit/text normalization. Reject overbound before decode. Plan requires unique existing and incoming IDs, compares sameID recognized fields by sorted-key encoded bytes (including raw strings, dates, optional omissions, arrays/order). Exact duplicate skips; distinctID same-content remains separate. Any conflictingID rejects entire plan. Ordered additions and exact base fingerprint cannot be mutated externally. Existing order/content changes invalidate preview. No files read/written or locks created by decode/plan.

Apply checks loadError/base, append additions once through existing NotebookStore.persist snapshot+nonblocking sidecar protection, publish memory only after disk commit. No-op still checks base/loadError but writes nothing. Read-only preview is not authorization for automatic apply. Main-native snapshots must remain immutable across utility decode/plan and main confirmation; do not silently replan a stale preview. See task research/notebook-import.md before implementing reader/store/UI.

## 4. Error matrix
| Condition | Behavior |
|---|---|
| >50MiB | tooLarge before JSON parsing |
| Malformed/nonarray/missing required fields | fixed invalidFormat, no raw decoder error |
| Duplicate UUID in either collection | duplicateIdentifiers, no dedupe/regeneration |
| Same UUID different recognized content/bytes | conflictingIdentifiers, whole preview rejects |
| Existing recognized content/order differs | matchesExisting false; later apply must reject stalePreview |
| All exact duplicates/empty | honest no-addition plan, no write |

## 5. Good / Base / Bad
Good: native JSON retains historical omissions/raw Unicode; new UUID with same words stays a separate context. Base: exact reimport has zero additions. Bad: Analysis Equatable as identity equality, canonical normalization, conflict overwrite, auto regeneration or writing during preview.

## 6. Tests
NotebookImport fake/temp-only tests native export decode, raw/history/date/order, empty/duplicates/conflicts/stale binding, inclusive exact/over50MiB, redacted errors and actual temp-store no-write/no-sidecar. New test.sh entry compiles production helper. Full isolated suite/universal build after source changes. Store apply tests cover reopen/order/raw history/date/no-op/no-sidecar, stale preview after save/delete/reload, external byte changes, loadError, failed atomic write/retry and separate-process busy lock/release retry. File-reader tests cover exact/over50MiB, regular/missing/directory/unreadable/network URL rejection, protected private/case/symlink/dot aliases and allowed sibling prefix. FIFO uses bounded CLI subprocess to prove no writer wait. Native panels remain unexecuted; coordinator fake tests cover lifecycle without files or UI.

## 7. Wrong / Correct
Wrong: `entry.analysis == prior.analysis` to skip sameID; Swift string equality can hide NFD/NFC byte differences. Correct: deterministic encoded recognized-field Data comparison, no raw text rewriting.

Wrong: apply a re-planned candidate after the user saw older counts. Correct: freeze additions/base and reject stale preview before effects.

## Bounded protected reader — batch19
`read` requires file URLs for source/protected directory, resolves/standardizes aliases and rejects lowercased path-component prefix into app data before opening. Opens the resolved checked path with O_RDONLY|O_NONBLOCK|O_CLOEXEC, owns/closes its descriptor, fstat requires regular file and early size<=50MiB. Reads chunks<=64KiB with cumulative max+1 guard (growth after stat still rejects overbound), then existing decode. Missing/permission/IO errors have fixed unreadable guidance, nonregular files fixed ordinary-file guidance. No network URL opening or file writes. Path guard is accidental protection, not a sandbox against concurrent symlink/path substitution, and regular file IO has no strict interruption/latency guarantee.

Temporary Foundation probe confirms both standardize/resolve orderings identify protected symlink+parent path in this environment; no export guard defect inferred. Tests do not inspect actual private directories, devices, credentials or native file panels. Every direct compiler/test command uses nice10.

## Explicit native flow — batch20
NotebookImportCoordinator.begin/isCurrent/prepare/finish/cancel own main phases choosing/preparing/ready. Request is checked-Sendable lock-backed cancellation only. prepare accepted once per request, serial read/plan, queued skip and postread/main identity rejection. Completion remains main, keeps busy through preview until explicit finish; constructor/cancel has no IO. Unknown errors map fixed invalidFormat, typed failures retained. Inject worker/reader for deterministic CF-main-loop tests, no NSApplication.

Controller uses full store snapshot after explicit file choice (not filtered results), protectedDirectory mandatory, one request across panel/read/counts alert/apply. Export/import overlap blocked at controls AND action boundaries. Cancellation/window close/termination invalidates before any sheet completion; closed/invisible window cannot preview/apply late. No automatic commit or source reread. Base/loadError check before preview and core apply; additions append once only after confirmation; all-duplicate/empty uses guarded no-op and informational summary. Current unsaved analysis/active review never replaced. Existing search summary appends import phase/outcome so async filtering cannot hide operation outcome. No calls to activate/orderFront from async completions.

Native panel/alert/cancel/focus/layout/VoiceOver remains separate unexecuted acceptance; offline coordinator tests prove data/state callbacks only. User confirmation here describes future product UX, not a request for task approval.

### Explicit preparation cancellation — batch21
During phase.preparing, the import button becomes Cancel Import and stays enabled even if search is pending or loadError appears. Action checks this cancellation branch before normal ready/loadError/overlap guards, calls coordinator.cancel, updates fixed outcome and leaves window/search/review/analysis intact. It does not interrupt a native read already in progress; queued/late callbacks remain rejected by existing token guards. Choosing/ready use sheet's own cancel, import button disabled. Refresh actions after prepare and before ready preview so phase-to-button availability cannot lag. Existing fake coordinator cancellation tests cover state/effects; no mirrored title test or native UI claim.

Batch34 outbound alignment: successful native JSON backups also enforce maximumBytes after final formatting, so pretty-print overhead cannot produce a declared backup above this input bound. Oversize export preserves destination and asks for filtered batches; decoder bound/schema remain unchanged.

For an empty addition set, call guarded applyImport directly and report the no-op only after it succeeds. The store validates load status and the frozen base even in this case. Additional preview validation is necessary for nonempty additions, where the confirmation sheet separates preview and commit.

### Cooperative cancellation during preparation
The coordinator supplies its request's throwing check to the reader and planner. Direct callers default to a no-op. Check before 64 KiB reads, before decoding, on entering decoded-ID validation, periodically while indexing IDs, before each incoming comparison, and before encoding the frozen base. Throw outside IO and JSON error translation so cancellation unwinds through descriptor cleanup. The coordinator still rejects invalid results on the worker and rechecks identity on main. Cancellation cannot interrupt an in-progress synchronous read, decode or fingerprint. Duplicate IDs in either list still take precedence over conflicting content. The existing-ID lookup stores indices into the immutable existing array.

### Frozen array reuse
The plan retains the original immutable SavedAnalysis array by value and computes its complete sorted-key encoding in the same initializer on the worker. Different counts fail, empty collections match. With equal nonzero counts, only identical storage during two overlapping withUnsafeBufferPointer scopes can skip re-encoding. Never retain addresses or compare raw struct bytes. This relies on immutable value fields and Array copy-on-write. Revisit if adding mutable reference state. For separate storage compare the complete encoding, including after reload or restoring a detached copy. Test canonical-equivalent byte edits with unchanged IDs and count, independent decoding, restoration and stale previews. The model check never replaces loadError, sidecar or exact disk validation.
