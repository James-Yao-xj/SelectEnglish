# Optional in-memory recall drafts

## 1. Scope / Trigger
Explicit per-card self-comparison text and same-card hide in a fixed practice round. No persistence, provider or automatic grading.

### Source/privacy feasibility
ForceClickMonitor excludes own process before scheduling. main.externalForegroundApplication excludes own PID for menu/hotkey; automatic capture publication rechecks same external identity. Browser copy validates original supported browser PID/launch/window. Diagnostic targets exclude own PID. Inspected source only, no actual workspace/AX/clipboard or OS-input privacy claim. NSAlert accessoryView/beginSheetModal and plain NSTextView automatic substitution controls exist in installed SDK for deployment13; no UI objects instantiated in development checks.

## 2. Signatures
- `roundID: UUID`, `currentRecallDraft: String`
- `setRecallDraft(_:forRound:cardIndex:) -> Bool`
- `hideAnswer()`, `revealAnswer()`

## 3. Contracts

### Pure model — batch44
NotebookReviewSession.roundID is transient edit ownership, distinct from currentID (source record UUID shared by sibling cards). Value copies preserve identity; all new/private-card constructors (fresh/short/marked/shuffle/ordered restart) generate new identity and empty drafts. Private [Int:String] stores exact per-position user text; currentRecallDraft returns current value or empty. setRecallDraft(_:forRound:cardIndex:) accepts only matching roundID and CURRENT index, returns false unchanged for stale edit; empty removes only that draft. No normalization/provider bound/automatic comparison/grading/Codable/IO.

Draft edits never reveal, change marks/coverage, alter prompt/answer/source/pronunciation or unlock reverse audio. Navigation/gap/boundary operations preserve per-position content with existing reveal rules. New/derived rounds clear logical draft state; closing UI will release its round. No secure-memory-erasure/encryption/system-input-service offline promise.

Saved-data projections only feed providers/speech/export/store. CSV formatter restartedRound discards drafts; native export captures a stripped restartedRound BEFORE holding save-panel/worker closures, avoiding unnecessary private draft retention in pending exports. Existing record TXT/JSON encoders only take SavedAnalysis arrays. Actual synthetic draft sentinel tests must exclude content from output and notebook/sidecar while caller retains draft/hidden answer state.

## 4. Validation / Error Matrix
| Input/action | Result |
|---|---|
| Stale round or noncurrent index | Setter returns false, no draft/state mutation |
| Cancel editor | Prior committed draft retained |
| Empty Keep | Current draft removed, no reveal/count change |
| Hide current answer | Answer/reverse pronunciation nil; past reveal events, draft and marks retained |
| Late native callback | Ignore unless owned alert, visible owner and current model round/card still match |

## 5. Good / Base / Bad
Good: sibling word cards sharing one record UUID retain separate raw drafts. Base: no draft remains empty and creates no file. Bad: use record UUID as draft key, grade automatically, or send private text to saved-data consumers.

## 6. Tests
All modes/directions/shared-record siblings/raw NFD/emoji/CRLF/whitespace/over-provider-bound local text, independent positions/COW copies, wrong round/index, navigation/gap/boundary retention, explicit reveal/mark independence, fresh/short/marked/shuffle/restart reset and old editor rejection. Real temp CSV/TXT/JSON output plus notebook bytes/no lock assertions. These do not prove native input/focus/keyboard delivery.

## 7. Wrong / Correct
Wrong: assign the model copy captured when the editor opened; it may restore old reveal/mark state. Correct: apply the guarded round/current-index setter directly to the current optional model at Keep. Wrong: serialize the session into study material. Correct: strip transient state before capturing the saved-card export flow.

## Native editor wired in batch45
Follow task research/recall-drafts.md. Explicit existing-menu accessory editor, generic card number only/no saved answer leak before reveal. Identity invalidated before close/terminate/new-round sheet end; callback checks pure roundID/index and owner visibility. No global key listener or automatic spell/correction/completion/replacement. Optional own-draft display may be composed ONLY in native read-only review body for manual comparison; never add it to model prompt/answer/speech or serializers. Define this UI scope before implementation, no new permanent row or main layout expansion required. No app-managed persistence/AI/speech/automatic export or scores.

### Native editor ownership and presentation — batch45
Existing round-menu item opens NSAlert accessory520x140 plain NSTextView only explicitly. Current draft prefilled after disabling continuous spell/grammar/correction/completion/quote/dash/replacement/link/data detection/smart insert-delete. Generic card metadata only, no saved answer/source hint. First responder configured, default return cell cleared, Keep Command-Return/Cancel Escape scoped to sheet; no global hooks. Native key delivery/multiline/IME/focus unexecuted.

reviewDraftAlert identity invalidated BEFORE buffer/reference clear and endSheet on actual navigation/new/marked/shuffle/restart/close/terminate. No-op navigation returns before cancelling. Callback identity+visibility then current model roundID/index setter; no stale overwrite, cancel preserves prior stored draft, empty Keep removes. Mutating the current session in place preserves intervening reveal/mark changes and avoids forcing a draft dictionary copy for every edit. No secure-erasure promise.

Own draft section is composed ONLY in native reviewView, under own-draft heading; saved prompt/answer/pronunciation/serializers unchanged. Body helper restores previous clip coordinates after accepted edit (native layout/scroll behavior unverified); export callbacks still summary-only. No extra row/main window resizing or permission/provider/capture/speech/grade/store effects. Ordinary plaintext, not secure/encrypted input; OS/input-method policies outside app-managed guarantees. App-owned source capture exclusion inspected, no actual AX testing. Pure ownership/output tests44 apply, native wiring gets source/universal-build review rather than mirrored string tests.

## Same-card re-hide — batch51
NotebookReviewSession.hideAnswer() only clears current visibility; raw cards, roundID/index, drafts, marks and prior unique explicit-reveal coverage remain. Repeated hide is idempotent, subsequent reveal does not double-count coverage. Reverse pronunciation returns nil again; forward saved English projection remains available. Native existing reveal button toggles purpose/title/AX label, stops owned review speech before hiding and refreshes display, with no new row or automatic replay. Same-card editor ownership remains valid and current-model commit preserves visibility. All modes/directions/raw/shared-ID/private draft/mark/count regressions and actual temp-store no-write check required. Native keyboard/layout/audio acceptance remains separate.
