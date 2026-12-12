# Final offline acceptance and review evidence

The authorized improvement window ran2026-12-12T03:13:37Z–11:13:37Z and has ended. This final offline review follows the cumulative interim review through batch70; finalization observed at 2026-12-12T11:17:59.212541+00:00. Source baseline5889206 on main. Work remains local and unpublished; local work/archive/journal commits record final lifecycle state. Paths below are relative to repository root. Native acceptance remains explicitly deferred.

## Feature and effect matrix

| Feature | Effect boundary | Offline evidence | Native acceptance still required |
|---|---|---|---|
| In-app learning guidance | Existing scrollable help explains actual learning/export/import/speech/keyboard entry points and data boundaries, no new actions | Copy checked against actual labels/fallback/consumer limits, unsigned compilation; backend unchanged | Actual reading/scroll/focus/VoiceOver usability |
| Favorites search/order | Literal existing-field search, temporary NFC comparison; explicit stable date order, default stored order unchanged | NotebookSearch; NotebookSearchAsync gates queued/inflight/late-main requests, same-query order change, blank sort, raw bytes/no writes | Typing/clear/sort focus, picker selection/scroll at scale |
| Popup Escape routing | Existing local monitor consumes Escape only from visible popup window, forwards foreign/unknown owner keys | Synthetic owner metadata preserves pending capture for draft/settings/notebook Esc; own-popup dismissal/invalidation, non-Escape/hidden forwarding | Physical keyboard/menu/IME/alert responder delivery unexecuted |
| Managed-window Close | Native File Command-W only own key settings/notebook/diagnostic/help/review, no attached/parent sheet, preserves performClose delegates; popup excluded | Installed SDK/source guard inspection and universal compilation, backend unchanged | Actual close/sheet/focus/VoiceOver behavior |
| Find shortcut | Native Edit Command-F only for an existing current-key notebook window, no show/global event hook | SDK current-protocol/source guard inspection and unsigned compilation; backend unchanged | Actual keyboard/focus/VoiceOver behavior |
| Favorites captions | Display-only1024-scalar/55-grapheme budget and whitespace collapse, UUID mapping unchanged | NotebookSearch control whitespace/NFD/emoji/huge grapheme/empty/duplicate-caption identity/raw-record invariants | Actual native row rendering and focus |
| Recall modes/directions | Frozen current-result cards; current English or saved meaning only; explicit reveal | NotebookReview all3modes/2directions, history/eligibility/source bytes/answer isolation | Mode/direction controls, native text layout/accessibility |
| Same-card hide/re-reveal | Existing reveal control toggles current visibility only; retains draft/mark/raw deck/round and prior reveal events, stops review-owned playback and relocks reverse English | All-mode/direction state/raw/private-draft/shared-ID/repeat-hide/re-reveal and stored-snapshot no-write checks51 | Actual button fit/focus, current-model editor interaction and audible stop/reverse gate |
| Short/marked/shuffle rounds | Explicit10/20/all, selected-start/no-wrap; card positions, not source UUID, determine marks | Ordered slice/permutation/multiplicity/selected-end/derived reset tests | Control fit, end/close/new-round interactions |
| Ordered current-round restart | Explicit exact-snapshot repeat/reset, no store re-read or subset expansion | All modes/directions/full-middle/short/marked/permuted/single/raw/state/no-write/post-delete tests | Native restart menu, one-card availability, speech stop and focus |
| Reveal coverage/gap jump | Actual unique reveal events only; explicit earliest-unrevealed move, no automatic reveal/deck mutation | All-mode/direction middle/skip/back/noop/full/duplicate card/derived tests, hidden reverse audio retained | Progress readability, navigation/VoiceOver delivery |
| TXT/native JSON export | Explicit visible snapshot, utility atomic write outside runtime directory | NotebookExport raw/history/date/order/subset/replacement/failure/protected aliases/reopen; JSON exact50MiB consumer-bound+one-byte-over destination/store preservation, no notebook write | Actual save-panel scope/cancel/overwrite/focus |
| Q/A CSV export | Current visible records/captured mode+direction, all eligible cards/full answers, fixed cell prefixes,50MiB bound; not backup | Independent Python csv parser all modes/directions/raw/history/multiline/Unicode-adjacent literal quotes/duplicates/outputbudget/no-state/no-store; refined50-card versus active10-card test | Native format/eligibility/scope menu/save panel; no third-party learning-tool compatibility claim |
| Optional recall drafts | Per-position raw in-memory drafts/transient round identity/stale edit rejection, explicit Keep/Cancel; native-only own draft display, no store/provider/voice/export | Model44 all modes/directions/raw/COW/ownership/reset plus actual CSV/TXT/JSON/store sentinel exclusion; native45 source/universal compile | Actual multiline/IME/Return-CmdReturn/Esc/focus/close/navigation/stale edit delivery; ordinary text, no secure/offline-system guarantee |
| Current fixed-round CSV | Exact frozen current deck/order/direction/full answers; protected atomic save, choosing identity invalidated before close, accepted write remains frozen | Independent parser+actual temp writer marked/single replacement/failure/protected aliases/last snapshot after loadError/store bytes; source lifecycle guards | Actual save panel/cancel/close/late delivery/status/layout, no native execution |
| JSON import | Explicit file->bounded protected regular reader->frozen additive plan->confirm->single guarded commit | NotebookImport malformed/50MiB/aliases/FIFO/raw/history/conflicts/stale/noop/real atomic failure+retry; NotebookConcurrency held-process lock/release | Actual chooser/preview/cancel/window close/miniaturize, phase control availability |
| Import preparation lifetime | Serial worker, checked cancel token/phase, cancelled queued reads skip and late result never callbacks | NotebookImportAsync fake readers/CF main loop, immutable full-store snapshot, queued/inflight/late-main/duplicate preparation, fixed failures | Sheet cancellation, no preview/commit after actual close/quit |
| Explicit system pronunciation | Lazy installed Alex only, ordinary text, selected source/card English; shared normal/slow runtime preference, no hidden reverse answer | Speech fake engine/registry/rate and weak owner-release tests61, pure SDK numeric bounds (no native objects), raw bytes/errors/sync+late tokens; native adapter compiles without instantiation | Installed Alex availability, physical audio/stop, popup anchoring, shared source-review ownership, VoiceOver |

## Cumulative source review

Reviewed tracked Analysis/Storage/ResultPopup/main/test script/concurrency diffs and untracked search/order/coordinators/review/export/import/speech sources, plus meaningful regression assertions. No additional blocking defect established in batch25. This is source review, not proof that no bugs remain.

- Search/order workers only publish latest identity; pending clears stale actions. Export/review/delete use already published visible records. Import captures complete store entries, not search/order projection.
- Import begin/prepare/ready identity spans chooser/read/preview. Source reader is regular-file/bounded/typed-error only. Close cancels before ending a sheet; async preview/confirmation check identity/visibility; stale base/loadError reject before mutation. Store appends once through existing persist, with no overwrite/replan. No-op creates no directory/sidecar. Cancel-read remains available with pending search/loadError.
- Review fixed card arrays preserve multiplicity/raw values; marks/coverage use positions. New/marked/shuffle/short rounds reset state. Current reveal independently gates answer and reverse speech, even after past full coverage. Gap jump moves only and retains normal navigation bounds.
- Speech factory is lazy; fake-only tests never query a voice or create native utterances/synthesizers. Native callback takes UUID while object is alive before dispatch; adapter/policy guards reject older events. Source changes/common invalidate and review changes/close stop the appropriate playback. Speech does not alter AI/capture pending-work meaning.
- Existing source provenance/Unicode/UTF16/native deadline, notebook exact byte snapshot/reload/duplicate-ID/nonblocking sidecar and API/credential/HTTP protections remain in the full offline suite.

## Current verification boundary

Final complete isolated offline suite passed at the deadline wrap-up, including the added fake-only Speech owner-release61 checks. Last product-source/resource build51 is unsigned arm64+x86_64 macOS13 and remains applicable; no app inputs changed afterwards. Final Python helper AST syntax, all9 implement/10 check context paths and32768-byte injection bounds passed. Source/spec/current-evidence whitespace checks passed; original historical artifact-provenance-43.json and artifact-provenance-50.json each retain their terminal blank line under the no-overwrite evidence rule. No rebuild was needed. Task-only outputs remain .build/learning-features-tests and .build/learning-features, preserving default daily outputs. The suite includes unposted synthetic menu/event objects and fake services only, not native interaction/provider/audio acceptance.

Final static provenance in artifact-provenance-final.json passes exact4file/no-symlink/source-equal public resources, arm64+x86_64 MACOS/minos13.0 and31 system-only dependencies.32-input canonical manifest SHA256 f9123884c58be22efedf31349652beb440dd5c89b07f0f5411fa27e10559935f; executable SHA256 1478850f934125a4052bf32224037043b67266635e368020a045bb2b405cfe15. Differences from historical50 are exactly PRIVACY.md, NotebookReviewSession.swift and main.swift from51; no input timestamp is newer than the binary. This supports recorded build freshness, not reproducible-build/nativeOS13/Intel proof.

Historical static artifact50 (observed build46, before51 same-card re-hide) passes exact4file allowlist/no symlinks, source-equal Info.plist/LICENSE/PRIVACY, arm64+x86_64 both MACOS/minos13.0 and31 unique system-only dependencies. See artifact-provenance-50.json and inspect-artifact.py for deterministic32-input canonical manifest/hash algorithm. Source input SHA256 41dcf3af33d4584c56d2e468322d23c0666cbab6346be4acf28b5cd7d4f5e76e; executable SHA256 0ef7e9288e2daec1ebe29ebffe836b1e02ba58f20fc17a59d44fd79f92a9a2f0. Reports20/43 are historical. This historical source/artifact pair does not cover51 inputs and is not reproducible-build or native OS13/Intel/runtime proof. No rebuild/suite/launch for this read-only inspection; no unchanged fingerprint repeats until source changes/final verification.

## Limits and intentionally deferred work

- No real app/window/view/chooser/alert/AX/clipboard/credential/user-notebook/voice/utterance/audio/provider/hardware interactions were used for task validation. Synthetic native menu models and SDK compilation do not establish actual UI behavior. The inherited MouseEvent suite creates unposted nil-window synthetic NSEvent objects for recorded-position metadata; no real event recording, posting or window creation. Keyboard ownership46 uses pure metadata. Do not describe the whole suite as using no AppKit/event objects.
- No live translation/semantic evaluation or learning-efficacy claim. Saved meanings may already contain English; prompts preserve them without redaction. Reveal counts/marks are user actions, not accuracy/mastery/scheduling; no persistent progress.
- Alex must already be installed; no fallback/download/permission path. Actual system processing is governed by macOS, not a promise of all-system offline handling.
- Import50MiB is per file, recognized native array fields/default dates only. Unknown future fields are not preserved. Path protection is conservative accidental protection, not a sandbox against concurrent substitutions. Regular IO/matching/sorting/native calls need not interrupt immediately on cancel.
- Permanent sidecar protects cooperating new instances only. Uncooperative/older writers/sidecar replacement and synchronous IO/power-loss guarantees remain outside scope. No waiting NSFileCoordinator or broad async/schema/Swift6 migration.
- Initial/resized window fit, sheet/focus delivery, large native menu rendering and VoiceOver remain unverified. Source constraints alone did not justify a speculative minimum-window patch.
- Rejected search research9/probes are evidence, not shipping alternatives; Probe build/test scripts do not include task research files.

## Deferred native acceptance checklist — NOT EXECUTED

1. Open favorites, type/change/clear search and sort repeatedly; ensure only latest list acts, UUID selection/deletion stays correct and status/counts remain readable.
2. Start every mode/direction/size near beginning/end, mark sibling cards independently, shuffle/subset, reveal/skip/jump earliest gap, close/reopen; verify hidden answers and new-round resets. Re-hide the same card after reveal: retain its draft/mark/past reveal count, keep earliest-unrevealed based on prior events, stop review-owned speech and relock reverse English; re-reveal must not double-count.
3. Export visible subset TXT/JSON/CSV and exact current short/marked/permuted deck CSV; compare scope/full answers without changing active reveal/marks/audio/scroll. Cancel save panels or close/reopen while choosing; ensure old callbacks cannot write or clear a newer flow. After confirmed write, change search/round/close and check frozen output and previous-selection feedback. Choose existing target/reject protected aliases, verify error/pending-search status and JSON byte-bound guidance.
4. Import synthetic duplicate/new/conflict backups, cancel chooser/read/preview, close/minimize/reopen during read, change favorites before confirm, trigger busy/read/write failure and repair/repreview. Confirm no unexpected overwrite or late sheet/commit.
5. With user permission in a separate foreground session, verify installed/missing Alex, normal/slow controls synchronized without auto replay, play/stop/source changes/review navigation/hidden reverse cards and shared ownership. Do not perform audio acceptance during this background task.
6. Edit synthetic recall drafts across same-record cards/modes/directions; verify Keep/Cancel/empty clear, body own-draft versus saved answer, no automatic reveal/score/audio, and no draft in export/store. Exercise Return multiline/Command-Return/Escape, navigation/new rounds/close/quit and late callbacks; verify ordinary IME/focus behavior with nonprivate fixtures. While the popup remains visible, Escape in draft/settings/notebook must reach its originating window without dismissing/invalidation of unrelated popup work; popup-focused Escape retains its own dismissal path. If same-card visibility changes while an editor is outstanding, Keep must preserve the current visibility rather than a captured old state; verify no-op boundary navigation preserves ownership.
7. Inspect default/narrow/resized window constraints, scoped Command-F/Command-W (including nil/startup/sheet/popup exclusions), keyboard focus and VoiceOver labels, round-actions menu and popup anchor/height while speech status appears. Compile success is not this acceptance.

## Local finalization ordering

The improvement window is over. Final checks passed; execute concrete local work commits before archive/journal without questions (user explicitly overrides markdown confirmation gates). Reconcile active-task path references in context manifests if archive tooling does not rewrite them; helpers already discover repository ancestors. Keep other tasks untouched. No push/release/publish. Schedule no more work after deadline.

Batch29 verification: complete task-isolated offline suite, unsigned arm64+x86_64 macOS13 build/plist, context7/8 entries, diff whitespace and bundled PRIVACY equality passed. Menu caption checks are string/synthetic-item checks only, no native display/AX interaction. Audit20 fingerprints remain historical.

Batch30 source-only display/interaction follow-up found no new blocking issue; source/build29 remain current. Caption string is not used as record identity or a source for search/study/export. No additional runtime test/build was needed.

Batch31 verification: complete isolated offline suite and unsigned universal build/plist passed after exact-snapshot ordered restart. Context7/8, whitespace diff and bundled privacy equality passed. Native menu/action/owned-speech stop remain compilation/source evidence only; runtime menu/focus/audio not exercised.

Batch32 final: refined nonnil+key-window Command-F wiring compiles in unsigned universal build32; context/diff/privacy equality passed. Existing complete offline suite31 covers unchanged backend. No actual keyboard/focus/AX interaction performed.

Batch33 final: unsigned universal macOS13 build/plist and context7/8/diff/privacy equality passed for managed-window close wiring. Complete backend suite31 remains applicable. No real window/keyboard/AX/audio/user-data interaction performed.

Batch34 final: real consumer-size mismatch reproduced with synthetic accepted50MiB input/pretty+66bytes. Exact final-byte bound import roundtrip and one-byte-over writer target/notebook preservation pass, complete isolated suite34/universal build34/context/diff/privacy equality passed. JSON now shares import maximumBytes; output bound is not a process-memory guarantee. Native UI/model/audio remain unverified.

Batch35: source-identified export completion message loss during pending search fixed by retained main-only feedback and common summary. Universal build35/context/diff/privacy equality passed; backend suite34 applies. Actual native race/layout unexecuted, no mirrored UI test.

Batch36 source-only retained-feedback/lifecycle follow-up found no new issue. Current-round CSV is an assessed next candidate (research only), not a delivered native feature. Runtime/build35 and full backend suite34 remain current; no redundant checks.

Batch37: pure exact-current-deck CSV overload and legacy delegation pass focused Werror/parser checks, complete isolated suite37 (including equivalent-full-API byte equality), unsigned universal build37/context8+9/diff/privacy equality. Native current-round save is NOT wired yet; existing notebook CSV scope unchanged. Dedicated notebook-round-export spec avoids enlarging30KiB notebook-learning injection.

Batch38 final: protected writer and explicit current-round native menu are wired. Complete isolated suite38, focused Werror/parser/temp writer checks, unsigned universal build38/context8+9/diff/current privacy equality pass. Record API output/scope remains unchanged; review export freezes exact deck/current order/full answers without active state mutation. Native panel/cancel/close/status/focus/audio not executed; source/compile evidence only.

Batch39: notebook-result choosing panel identity/close invalidation aligned with exact-round export. Universal build39/context8+9/diff/privacy equality pass; full backend suite38 applies to unchanged serializers/policies. Native chooser/late callback order remains unexecuted; deferred checklist expanded.

Batch40: short10/20 construction streams up to quota after first-eligible selected record/fallback; unchanged full-deck path is differential compatibility reference, not linguistic evidence. Sparse-history/all modes/directions/selections/within-record quota and existing invariants pass full isolated suite40, focused Werror Review checks, universal build40/context8+9/diff/privacy equality. Bounded default-compiler nice10 core timings5000records ten66–78ms before/0.01–0.49after, checksum unchanged; no native latency/peak guarantee.

Batch41: bounded projection/export source follow-up found no new blocker. In-app help now describes delivered learning functions inside existing scroll area, labels/fallback/actual reveal-event wording corrected before final universal build41. Backend suite40 applies; context/diff/privacy equality passed, no mirrored copy tests or native readability claim. Primary current-verification paragraph refreshed (prior28 summary was stale despite later appended evidence).

Batch42: one temporary final-main combined-guard mutation is caught by existing fake-only SearchAsync regression with controlled exit1/late queued publication assertion. Production source/tests unchanged, temporary mutant removed, suite40/build41 remain current; no redundant build/suite. Evidence limits recorded in research/search-publication-mutation.md.

Batch43: current static artifact provenance recorded without rebuild/launch. Primary verification/static boundary now identifies suite40/build41/static43, old20 fingerprints historical; all architecture/dependency/resource/file checks passed.

Batch44 final: pure private drafts/transient roundID/stale edit guards, current export pre-stripping and full isolated suite44 passed. Refined Werror/fresh CSV test uses an ASCII private marker so Unicode transformation cannot hide an output leak; actual CSV/TXT/JSON/store remain draft-free. Unsigned universal build44/context9+10/diff/privacy equality pass. Native editor not yet wired, no actual input/AX/audio/user data/model. Historical static43 hashes cover build41, not new44 sources.

Batch45: explicit existing-menu accessory draft editor wired; guarded current model commit, close/new/actual-navigation invalidation before sheet end, native-only own draft rendering and best-effort clip-origin restore. Privacy/help synchronized, refined universal build45/context9+10/diff/privacy equality passed. Model/output suite44 unchanged/applicable, no mirrored native UI/string tests or actual objects. Draft ordinary plaintext, not secure input or OS-wide offline guarantee. Historical static43 remains build41 snapshot, not current source.

Batch46: source-identified unscoped local Escape interception fixed by window-origin predicate, fake metadata route/effect tests pass Werror/full suite46/universal build46/context9+10/diff/privacy equality. Actual native event sequence not reproduced; keyboard monitor masks/global boundaries unchanged. Undo/Redo discovery was not implemented or claimed broken.

## Batch47 ownership knowledge capture

The Escape routing retrospective records implicit ownership, event-to-effect and assertion-coverage causes without native reproduction or failed-fix claims. The shared cross-layer guide distinguishes source-window, request, chooser and round/card identities; popup mouse cancellation retains its separate event domain. Context inputs remain within32768 bytes. Documentation only: complete isolated suite46 and unsigned universal build46 remain applicable; static43 remains historical. No extra tests/build/hash, staging or completion bookkeeping.

## Batch48 draft consumer/lifetime follow-up

Source tracing confirms draft display is separate from provider/save/speech/export inputs. Exact-round export strips drafts before asynchronous capture; current-model callback guards and cancellation-before-replacement remain intact. No new issue or production/test changes. Suite46/build46 remain applicable; native sheet/input/scroll/IME behavior remains unexecuted, with no secure-memory-erasure claim.

## Batch49 async harness lifetime scope

Source audit confirms SearchAsync/ImportAsync bounded fake waits and main-loop watchdogs, plus separately bounded FIFO-child regression. This is not a suite-wide compiler/process timeout guarantee; the independent CSV process has no separate total timeout. No demonstrated gap requiring changes; suite46/build46 apply without repeated execution.

## Batch50 guidance and current artifact

Import/export messages match typed failures, additive confirmation and output bounds; no copy/runtime change needed. Read-only artifact50 refreshes prior build41 provenance for current build46, without rebuilding or launching. All static checks passed; full suite46/build46 apply and native acceptance remains deferred.

## Batch51 same-card re-hide

Existing reveal control now toggles explicit hide/reveal. hideAnswer preserves raw deck, round/card identity, private draft, marks and prior unique reveal coverage; reverse audio locks again, owned card speech stops before native hide. Focused Werror Review/full isolated suite51/unsigned universal build51/context9+10/diff/current bundled PRIVACY pass. No new row or provider/storage/serializer effects. Native input/layout/audio unexecuted; static50 now historicalbuild46.

## Batch52 same-card hide interaction scope

Source follow-up confirms past reveal coverage/gap semantics, mark retention/current-reveal editing, current-model draft commit and full-answer CSV copy remain consistent with explicit hide. Only review-owned playback stops; source playback is separate. No new issue or runtime/test changes; suite51/build51 remain applicable and native acceptance is deferred.

## Deferred standard editing affordance

Undo/Redo menu additions were assessed SDK-only and remain unimplemented. Text editor allowsUndo and default menu validation APIs do not constitute native responder/keyboard proof for the accessory sheet; no claim existing undo is broken. Revisit only with permitted native acceptance, not repeated identical source probing.

Implementation work commit: `eef503dbbdabbd795a738e901d23e2ed9486164a`. Final task evidence is committed separately before archive/journal.
