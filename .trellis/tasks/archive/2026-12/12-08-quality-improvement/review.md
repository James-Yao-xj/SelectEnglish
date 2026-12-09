# Final quality review

Status: original improvement window ended at2026-12-08T20:20:06Z. Final verification completed 2026-12-08T20:36:59.843128+00:00. Implementation is local and unpublished; user confirmed the local work-commit/archive/journal sequence; completion details are recorded in git history and the developer journal. Original base e110418. No further continuation will run.

## Improvements and evidence

| Area | Result | Evidence | Limit |
| --- | --- | --- | --- |
| Learning provenance | Live expressions quote complete source spans; overlapping valid spans remain discoverable; impossible token starts are skipped | Services source/HTTP, ellipsis/Unicode and long-token regressions; earlier batch8 optimization corpus | Source presence does not prove idiomatic meaning or translation accuracy |
| Notebook preservation | Reject observed external changes; nonblocking lock serializes cooperating writes; explicitly reload repaired/current disk state; preserve readable data on failed reads/writes; reject duplicate record UUIDs | Temporary cross-process lock, stale-instance, corruption, read/write-failure, reload, repair and history tests | Older/uncooperative writers or sidecar replacement remain outside mutual exclusion |
| Capture lifecycle | All native mouse buttons reach existing popup dismissal/cancellation; diagnostics bind full process identity and clear stale content; expired selection results are discarded | Synthetic mouse events, shared identity tests, whole-app compilation | Physical input, AX compatibility and diagnostic picker interaction unverified |
| Failure guidance | HTTP and common network failures supply fixed actionable messages; blank model content is identified as empty | Mock HTTP/code-message tests, no automatic retry assertions, transport cancellation tests | No actual provider response or frontmost popup observation |
| Endpoint configuration | Reject explicit invalid service ports and multiline keys before save/request while retaining valid custom endpoints | Valid boundary/exact-origin/header tests, zero-request invalid-port/multiline-key tests | General custom-provider compatibility remains provider-specific |
| Input boundaries | Empty/whitespace/overlong source and blank keys produce local errors without HTTP; AX UTF-16 limits preserve complete text | Request counters, temporary size-guard mutation, Unicode range/marker/direct-selection tests | Extraction tests use fake AX; no OS selection read performed |
| Settings draft | Repeated show/restore preserves unsaved fields; successful save/close still clear typed keys | Source lifecycle review and whole-app compilation | Actual window interaction unverified |
| Native control names | Five settings/picker controls have fixed purpose labels | Source review and universal compilation | VoiceOver interaction unverified |
| Historical data | Old records open without implicit rewrite and coexist with new records | Mixed notebook/over-limit historical Unicode roundtrip, raw-byte and display-section tests | Model results already saved are not reclassified |

## Verification state

- Final complete offline suite: passed after the deadline with current source and tests, using isolated outputs.
- Universal unsigned build: passed after latest production edit in batch60, for arm64/x86_64 with deployment target13.0, lipo and plist checks.
- Normal language-mode warnings-as-errors typecheck passed during batch12; later changes have compiled through the universal build.
- Diff whitespace checks passed throughout. No release, remote push, actual credential read, user notebook access, native clipboard use, application launch or page navigation.
- Batch60 current task-only bundle inspection found exactly four allowlisted files, matching current public resources and system-library dependencies/minos13.0 for both slices; no real old-OS/Intel execution.
- Temporary scale sample verified1000/10000-record storage operations and reopen counts; it is not UI-scale or general performance evidence.

## Deliberately deferred

- Waiting NSFileCoordinator remains deferred. Batch46 uses a nonblocking permanent sidecar lock for cooperating new instances; it adds no ownership wait or automatic retry. Existing synchronous IO costs remain, and uncooperative writers/sidecar replacement are outside the guarantee.
- Dotted-term classification: current no-space-fragment policy remains; no broad punctuation heuristic introduced.
- Swift6 strict-concurrency migration: original HEAD already emits extensive opt-in isolation warnings. No unchecked conformance added to hide them.
- Real hardware/AX/provider/UI checks: omitted to respect the user's foreground constraint.

## Change boundary

Production changes use five existing Swift sources (Analysis, Storage, PopupMouseEvent, ResultPopup and main), SelectionExtraction, SelectionReader, ClipboardSelectionTransaction and one pure shared SelectedTextLimit helper. Regression changes are in Services/Selection/MouseEvent/Clipboard suites and a new bounded NotebookConcurrency process test; explicit test compiler inputs include the shared helper. Evaluation/troubleshooting docs, macOS contracts and the shared cross-layer validation guide are synchronized. Public fixtures align with live structural/source validation; three added semantic cases remain explicitly model-unevaluated; historical reports are unchanged. Task records and a temporary-file coordination worker preserve evidence; the worker is not part of the app bundle.

## Handoff

Implementation/spec review and offline verification are complete. The user approved the final commit plan. Work commits precede archive and journal recording; journal-draft.md preserves the prepared record, and the actual journal receives real work hashes. This non-PR-backed task stayed on main, so later archive uses the script's supported --skip-branch-validation option. The approved sequence retains the existing main branch and excludes other tasks.

Task helpers now discover the repository from either active or archived locations; after archive invoke them under the archived task directory. No native/provider acceptance is implied by the checks below.

Current task-only build output: `.build/quality-improvement/SelectEnglish.app`. Run `python3 .trellis/tasks/12-08-quality-improvement/build-isolated.py` to build/test without changing default build output; use --skip-tests only after a separate passing suite. This helper does not sign or launch. Its test phase uses test-isolated.py; run that helper directly for an isolated suite without building. Test output is .build/quality-improvement-tests, preserving default .build/tests.

## Deferred native acceptance checks

These checks require a later foreground session; none was performed during this background task. Use only synthetic/public text and temporary favorites.

- Open settings, enter an unsaved endpoint/model draft, reopen from the menu, then minimize/restore: the draft should survive. Confirm secure input is cleared after save/close and names for all five labelled controls are understandable in VoiceOver.
- Show a result and dismiss with middle/side buttons outside it; repeat during a pending capture. Confirm no late result reopens the popup. Synthetic monitor/matching tests do not prove physical delivery.
- Select a diagnostic target, exit that application and try reading: stale source/results should clear and refresh guidance should appear, with no AI request.
- For a temporary notebook, simulate an external edit or corrupt/repair cycle, then use explicit reload: readable rows should be retained on failure, delete disabled until recovery, and the current unsaved analysis preserved.
- In a separately configured live-provider session, assess public evaluation examples for translation/meaning/source-span quality. Record provider/model/date and failures separately from offline structural checks; retries can incur charges.
