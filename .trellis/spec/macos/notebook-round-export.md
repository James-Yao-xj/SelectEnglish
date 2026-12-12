# Explicit current fixed-round CSV export

## 1. Scope / Trigger
Explicitly save the exact active fixed deck, including short/marked/shuffled subsets, as study material rather than a native backup.

## 2. Signatures
- `NotebookCardExport.data(for: NotebookReviewSession, byteLimit:) throws -> Data`
- `NotebookExport.write(_: NotebookReviewSession, to: URL, protectedDirectory: URL) throws`

## 3. Contracts

### Implemented pure boundary — batch37
NotebookCardExport.data(for session:NotebookReviewSession,byteLimit:Int=maximumBytes) creates a restartedRound copy and serializes every card from index0 in its exact current order. Same mode/direction/full answers/fixed Question and Answer cell prefixes/literal quote escape/UTF8 CRLF output50MiB inclusive bound. It never reconstructs from source UUIDs or changes/expands a short, marked-only or shuffled deck; multiple cards can share a source UUID and remain separate.

Existing data(for entries:mode:direction:byteLimit:) creates the usual full eligible record-derived round then delegates. Its existing defaults/output/eligibility remain unchanged. Equivalent full record/snapshot API output must be byte-identical. Caller index, prompt/answer visibility, marks, revealed coverage and reverse pronunciation permission remain unchanged. No storage/provider/capture/speech or current-mode picker access.

## 4. Validation / Error Matrix
| Condition | Result |
|---|---|
| Protected runtime path/alias | Reject before serialization or write |
| CSV exceeds output budget | Fixed size guidance; no atomic destination replacement starts |
| Cancel/close while choosing | Invalidate owned panel before ending sheet; no write |
| IO failure after explicit acceptance | Fixed guidance; captured deck and live session remain unchanged |
| Later store load error | Existing saved-card snapshot can still export without rereading damaged store |

## 5. Good / Base / Bad
Good: marked two-card subset from one source UUID exports exactly two cards in current order. Base: one-card round exports one full Q/A. Bad: reconstruct from source UUIDs, expanding siblings or rereading newer favorites.

## 6. Tests / Evidence
Independent Python CSV parser reads temp output for all three modes/two directions, full selected-middle/short/marked/permuted/single decks. Expected order uses a separate copy traversed with previous()/next(), avoiding the restart projection as the test oracle. Exact two columns/row count/raw bytes/full answers, duplicate/shared-ID multiplicity, caller-state immutability, inclusive byte bound/one-under failure and notebook bytes/no sidecar are checked. No actual spreadsheet/native UI/user files/audio.

## 7. Wrong / Correct
Wrong: export only from the current navigation index or mutate the live session to reveal answers. Correct: use a fresh restartedRound copy, begin at zero, reveal saved answers only in that formatter copy. Wrong: old chooser callback clears a newer flow. Correct: check owned panel identity before changing flags or writing.

## Staged native writer/action boundary (implemented batch38)
Native wiring follows active research/current-round-export.md. Separate explicit current-round action, frozen deck and honest card/mode/direction/full-answer scope; existing notebook CSV remains all-visible-record scope. Reuse protected early destination guard and atomic utility write, no source UUID expansion or new equality requirement for sessions. Share import/export overlap lifetime. No automatic export or provider/grades/spacing/persistence/schema changes. Close/new-round/status ownership is defined below; no late window presentation or active-answer reveal.

## Protected writer and native lifetime — batch38
NotebookExport.write(session,to:protectedDirectory:) shares extracted private early protected-path guard and atomic write with existing record writer; old Format/defaults/equality unchanged. Tests actual marked2shared-record cards/one-card replacement/directory IO failure/live+symlink guard/store+sidecar invariants, plus existing frozen deck after later unreadable notebook. Writer never reads/revalidates live store; native permits an existing session even with later loadError.

Native existing round-actions pull-down now includes explicit CSV export. Freeze session/card count/mode/direction at click; current-scope notebook exporter remains unchanged. Global exportInProgress and importer busy exclude overlapping panels/writes, action rechecks even if a menu is stale. reviewExportPanel identity owns choosing phase: close/termination invalidates identity before endSheet; callback requires same panel, OK and visible owner before writing. Cancelled callback never clears a newer flow or starts IO. Once OK starts captured utility write, close/new-round need not interrupt it; global overlap remains until completion, no late show/alerts/session mutation.

Review-specific last feedback explicitly describes previously selected scope; same outcome retained in notebook summary. updateReviewSummary only updates label, so export lifecycle never resets text/scroll/answer/marks/reveal/audio. Shared speech is untouched. No extra vertical row. Native window/panel/focus/layout/close delivery is source/compile evidence only, not executed. No schema/import/AI/capture/score/progress persistence effects. CSV limit feedback now suggests fewer cards or narrower search as appropriate.

## Notebook chooser lifetime alignment — batch39
Original record-result export now has its own notebookExportPanel identity, mirroring current-round choosing lifetime. Entry requires existing visible notebook/no attached sheet; close/terminate clears identity before endSheet and only releases global busy ownership while choosing. Completion requires identity+OK+visible notebook before starting captured write; accepted write clears panel identity but holds busy until result. Cancelled old callback cannot clear newer export/import state. Both paths retain frozen input and last status without starting search. Source-only native lifetime inspection/build; no actual native close/callback ordering proof. Backend/writer unchanged, no mirrored UI test or unchanged suite repetition.

Accepted utility writes retain their captured scope across window close/new round; this is not a process-termination completion guarantee. applicationWillTerminate cancels choosing flows but adds no blocking drain of accepted IO. User guidance asks to wait for success before quitting the menu-bar app. No new termination wait, retry or native completion claim.
