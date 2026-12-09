# Design

Retain the current native architecture. Audit behavior at its owning layer: SelectionReader and capture transactions, Analysis live schema and transport, Storage persistence, and main controller state. Keep changes local to the confirmed defect and its callers. Preserve serialized notebook compatibility and existing public signatures where possible. Use temporary storage and injected services in tests; never inspect user keys. Each batch must state its behavior gap and changed-file boundary before implementation. Revert individual batches if regression checks fail.

## Explicit notebook recovery
Add a read-only reload operation on the existing store and an explicit native button. Decode disk bytes into locals before publishing entries/snapshot; clear loadError only after success. A failed reload retains the previous readable entries and snapshot, sets loadError and blocks writes until another successful reload. A missing file is an explicitly acknowledged empty snapshot and must not be recreated by reading. Do not reload automatically on window show, merge records, change JSON, add background ownership or acquire a write lock during reload. Main's button refreshes existing UUID-bound picker only; current unsaved AI analysis remains untouched.

## Consistent selected-text bound
Use one pure SelectedTextLimit.maximumUTF16Units constant for native extraction ranges/strings, clipboard previews, controller preflight and AnalysisClient preflight. This adopts the existing AX/AppKit20k bound across all routes, including long combining sequences. Preserve raw text and empty checks; no truncation/normalization in capture or transport. Update explicit test.sh inputs for the shared file and test exact/over Unicode boundaries, restoration and zero HTTP. Main rejects whitespace-only selection before configuration/credential work. No selection algorithm, provider, schema or thread-model change.

## Cooperating notebook writers
Use a permanent empty sibling .lock file and flock(LOCK_EX|LOCK_NB) across comparison, encode, atomic write and in-memory publication. Acquire once; contention immediately reports a retry/reload error with no automatic retry or waiting for ownership. Close on every path, never unlink the sidecar, and retain observed byte checks for stale snapshots. Lock creation/open failure leaves data and memory unpublished. Reload stays read-only/unlocked because data replacement remains atomic. This coordinates new cooperating instances only; old/uncooperative programs or sidecar replacement remain outside the guarantee. File IO retains existing synchronous costs; no NSFileCoordinator or async/schema migration.

## Single-line credential preflight
Share a pure AIConfiguration.validateKey check between nonempty newly entered settings keys (before saveBound) and AnalysisClient (before header/HTTP construction). Reject empty/multiline input with fixed guidance; preserve existing blank-field retention and UI outer-whitespace trimming. Do not read/rewrite saved key files, normalize accepted key bytes, log key material or claim remote authentication. Test CR/LF/CRLF/Unicode line separator with local error/redaction and zero mock HTTP.

## Unambiguous notebook record identity
Require unique UUIDs after decoding, before publishing a disk snapshot. Preserve ambiguous original bytes rather than guessing which duplicate row to keep or assigning new identities. Reuse existing reload-error retention/write block/recovery. This adds no JSON field, migration, model validation or UI indexing fallback.
