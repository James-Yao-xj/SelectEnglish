# Quality improvement audit

## Baseline
- Base: e110418; product worktree clean before planning artifacts.
- `bash Probe/test.sh`: all offline suites passed on 2026-12-08.
- Initial baseline preceded product edits; user subsequently approved implementation.

## Confirmed finding: fixed expressions can be unrelated to source
- Owner: `Probe/Sources/Analysis.swift`, `Analysis.validated(source:)`.
- Prompt requires expressions present in the source. Validation checks expression fields/count, but source correspondence applies only to vocabulary.
- Offline temporary harness compiled the real Analysis.swift, constructed a complete response with expression `kick the bucket`, and validated it against `This is a book.`.
- Observed: validation succeeded. The display path labels it as a fixed expression and the notebook can save it.
- Impact: misleading learning material can be displayed and retained despite an otherwise structurally valid response.
- Candidate boundary: Analysis.swift and Services regression tests. Preserve historical decoding and empty expression arrays.
- Design decision to resolve before a fix: original contiguous forms versus lemmatized/discontinuous idioms. Do not blindly apply vocabulary matching if it rejects legitimate expression representation.

## Reviewed without confirmed findings
- Controller generation checks surround credential lookup and HTTP publication.
- Notebook commits to disk before publishing entries; corrupt loads block later writes.
- Clipboard transaction uses observed version guards and refuses stale data; OS writer attribution remains an acknowledged limit.

## Pending
- Continue capture/cancellation, response parsing, and persistence audit.
- Repeat integration verification after each product batch.

## Batch 1 implemented and verified
- User approved implementation with a strict background-only constraint.
- Fixed unrelated expression acceptance; prompt now asks for original contiguous spans, including intervening words for separated idioms.
- Fixed overlapping source-match skips. Added failing regression first: real service test exited 133 with a vocabulary-source error for `ana ana` in `A banana ana ana sequence.`. Advancing from rejected match start resolves it.
- `nice -n 10 bash Probe/test.sh`: all suites passed, including historical notebook compatibility and new expression HTTP rejection.
- `nice -n 10 bash Probe/build.sh --unsigned --skip-tests`: arm64 and x86_64 compilation, lipo verification and plist lint passed. App was not launched.
- `git diff --check`: passed. No foreground, AX, clipboard, real key or paid API access.
- Remaining: continue audits of response parsing and persistence; final full-scope review at end of work window.

## Batch 2: stale notebook snapshot protection
- Confirmed with two temporary NotebookStore instances: after first writer creates a favorite, a stale instance replaces it. Regression failed with `external creation blocks stale writes` before the fix.
- Storage.swift retains exact last-loaded/written bytes and compares disk before mutation. Changed/removed/created files cause an actionable error without replacing the current file or publishing stale entries. Missing files are distinguished from other read errors.
- Added regressions for external creation, external update before delete, and corruption after load. All offline suites pass.
- This is an observed-change guard, not a lock or a compare-and-swap transaction; simultaneous writes after the check remain a documented limitation. No automatic merge or new file format.
- Batch 2 unsigned universal build: arm64/x86_64, lipo architecture verification and plist lint passed. `git diff --check` passed. App not launched.

## Batch 3: persistence failure coverage
- Added real temporary-filesystem regressions for external file deletion, a directory replacing the notebook file (read error), unchanged memory after failure, and retry after restoring exact prior bytes. All pass with the production store.
- `nice -n 10 bash Probe/test.sh`: complete offline suite passed; `git diff --check`: passed. No product code changed in this batch, so the previously passed dual-architecture build remains applicable.
- Response parser review: trims surrounding whitespace, unwraps fenced JSON, decodes live schema, validates against source, redacts provider bodies, and checks cancellation after transport. No additional confirmed parser defect this pass.
- Next audit: capture cancellation and event-order invariants; avoid changing native behavior without evidence.

## Batch 4: complete popup mouse-button subscription
- Audited deferred handoff, generation/permit guards, original timestamps and queued-capture cancellation. No additional defect established in those boundaries.
- Confirmed source omission: both ResultPopup event monitor masks excluded otherMouseDown, so middle/side mouse buttons could not reach dismissal/cancellation handling.
- Added one shared all-button mouse-down mask in PopupMouseEvent and used it for both monitors. Local Escape remains in the local mask. No CG tap or global keyboard change.
- Expanded synthetic mouse tests across left/right/other events, recorded inside/outside positions and hidden pending cancellation. No real events, app activation or native clipboard access. Full offline suite and diff whitespace check passed.
- Batch 4 universal unsigned build passed for arm64 and x86_64 with lipo/plist checks. App not launched. Next: audit build/release reproducibility and error-state consistency without running release/publish actions.

## Batch 5: release and evaluation consistency audit
- Read build/release scripts, CI workflow and release-evidence contract. No release execution, signing identity access or publishing performed.
- `bash -n Probe/build.sh Probe/test.sh Probe/release.sh`: passed. Reviewed staging cleanup, resource allowlist, architecture/minimum-OS checks and receipt failure preservation; no new demonstrated script defect.
- Fixed stale evaluation expectation: source `turned the tide` was still described with lemma `turn the tide`, conflicting with current literal source-span validation. Updated that case and scoring instructions, including separated expressions with intervening source words. Historical evaluation observations were left intact.
- JSON parsing and `git diff --check`: passed. No product code changes in this batch; previous offline/universal results remain applicable.
- Next candidate to inspect: isolated dotted abbreviations and technical term queries in the single-word validation contract (do not change until reproduced).

## Batch 6: dotted-term candidate investigated, not implemented
- An exploratory regression confirmed `U.S.`/`Node.js` can pass with empty vocabulary. However, the existing macOS review contract explicitly excludes no-space punctuation-separated fragments from single lexical words. A universal internal-dot connector rule would also classify `Hello.World` as one word.
- This evidence establishes a product-classification boundary, not an unambiguous implementation defect under the current contract. Removed the exploratory expectation; no dotted-term production change. Future work should define abbreviation/technical-token recognition before broadening it.
- Checked spec consistency after batch4: updated the older broad event-mask prohibition to preserve the CGEvent tap/global-keyboard boundaries while referring to the authorized native all-button popup rule.
- After removing the exploratory dotted-term expectation, the complete offline suite and `git diff --check` passed. No product changes in batch6; last universal build remains applicable.

## Batch 7: cumulative review and boundary-search performance
- Reviewed all production/spec/test changes for schema compatibility, state publication, source correspondence and monitor wiring. No new compatibility issue established.
- Synthetic near-limit source (19,990 repeated `a` plus ending text) with a 10,000-character partial-token vocabulary response took 1.047s to reject using current unoptimized Swift build in an isolated terminal harness.
- Kept overlapping search correctness but skip candidate starts that the existing boundary predicate already proves invalid. Same harness rejected in 0.008s. These are single local stress measurements, not provider latency or a general performance claim.
- Added long-token rejection and later-complete-span regressions. Existing overlap, inflection, technical punctuation, expression HTTP rejection and historical tests passed. Complete offline suite, diff check and unsigned universal build passed after the production optimization.

## Batch 8: matcher differential audit and cancellation review
- Temporary harness used the actual matcher with only visibility changed, plus a reference version that advances one character after every rejected match (before the skip optimization). Both retain overlap correctness.
- Stable synthetic seed 76291; 40,000 candidate iterations, 39,300 nonempty comparisons. Corpus includes case, digits, spaces/newlines/tabs, hyphens/apostrophes, technical punctuation and Unicode letters. All compared results agreed. This is sampled equivalence to the reference, not proof of semantic learning quality or exhaustive Unicode behavior. No user text used.
- Re-read controller credential/copy/HTTP completion guards and invalidation ordering. No new cancellation/publication defect established.
- No production edits this batch. Last full offline suite/universal build remains applicable; diff whitespace check passed.

## Batch 9: diagnostic target expiry
- Source audit found `readTarget()` silently returned when its PID no longer resolved, leaving old source/results and status intact. Picker also retained only PID, so process reuse had no launch-date guard at this boundary.
- Bound diagnostic items to existing SelectionCommandIdentity (PID+launch date); refresh preserves full identity. Missing/terminated/reused targets now enter the existing invalidation/source/result-clear handler with a diagnostic-specific refresh message. Valid diagnostic capture remains offline.
- Existing shared identity regression suite covers process switch and PID reuse. Full offline suite and unsigned universal arm64/x86_64 build passed, with lipo/plist checks. `git diff --check` passed. No new abstraction, real process capture, or foreground UI test.

## Batch 10: UTF-16 capture boundary coverage
- Reviewed selection call/length bounds, popup screen clamping and copy transaction cleanup/version guards. No further demonstrated product defect.
- Added protocol-boundary regressions for `A😀é`: AX range/marker length 4 succeeds unchanged, length 3 (grapheme count) fails. Direct selection at exactly 20,000 UTF-16 units succeeds unchanged; one extra unit fails without truncation. Tests use the actual extraction algorithm and fake AX only.
- Full low-priority offline suite and `git diff --check` passed. No production edits in this batch; batch9 universal build remains applicable.

## Batch 11: actual failed notebook commit
- Added non-root temporary-filesystem fault coverage: save one favorite, make only its temporary parent directory mode0500, verify the original file remains readable, then attempt another save.
- Observed real write failure propagated; original bytes and in-memory record identity/count remained unchanged. Restoring directory permissions permitted a successful retry, retaining the original favorite. Test restores temporary permissions in defer; no user runtime files touched. Root runs explicitly skip this permission-dependent case.
- Complete low-priority offline suite passed, including the new fault test under uid501; diff check passed. No production edits, so batch9 dual-architecture build remains applicable.
- Settings save/delete and notebook load/error paths reviewed without an additional confirmed defect.

## Batch 12: compiler diagnostics and baseline concurrency audit
- Current full application `swiftc -typecheck -warnings-as-errors` passed with the installed compiler (Swift6.3.3 using its default language mode). This is additional diagnostic evidence, not a Swift6 language-mode migration claim.
- Opt-in `-warn-concurrency -strict-concurrency=complete` exposed actor/Sendable declaration warnings in UI code. Reconstructed original HEAD sources into a temporary directory and typechecked identically: exit0, 299 source warnings (ForceClickMonitor3, PopupMouseEvent1, ResultPopup123, main172). Thus broad strict-concurrency migration predates this task.
- Existing callbacks/UI operations were reviewed against their main-run-loop/main-queue ownership. No actual additional race established here. Do not silence these diagnostics with unchecked Sendable or batch actor edits; a deliberate migration needs callback-boundary design and its own validation.
- No production edits this batch; no UI launch, live data, native credentials or system permissions accessed.

## Batch 13: actionable HTTP failure guidance
- Existing non-2xx handling used the same address/key/model/quota advice for every status, requiring users to guess the failure class. Kept the numeric HTTP code while adding fixed guidance for redirects, 401,403,404,429 and5xx; unknown codes retain generic advice.
- No response-body parsing, automatic retry, endpoint alteration or request contract change. Guidance remains body/source/key safe.
- Added mock HTTP regression cases for302,401,403,404,429,500,503 and418. Each checks actionable message, original status code, no synthetic body/source/key exposure and one request only. Full offline suite and diff check passed.
- Batch13 unsigned universal build passed for arm64/x86_64 with lipo/plist checks; app not launched.

## Batch 14: actionable network failure presentation
- Controller previously localized only timeout; other common connection failures fell through to system error text. Added AppError.analysisStatus(for:) to keep this small presentation policy offline-testable and reuse it in the existing guarded error handler.
- Fixed Chinese guidance for offline, DNS/connect failure, lost connections and TLS/server-certificate errors. Original timeout and other app validation messages remain. No retry, endpoint, TLS validation, cancellation or transport error propagation changes.
- Tests cover10 network codes with synthetic private localized details (not displayed for mapped errors) and preservation of app errors. Existing mock timeout/cancel and complete offline suite passed; diff check passed.
- Batch14 universal unsigned build passed for arm64/x86_64, including lipo/plist checks. No app launch or foreground operation.

## Batch 15: invalid custom service ports
- Offline harness against original validation accepted parsed ports0,65536,99999 as well as valid8443. Settings called that validator before saving credentials, so these invalid configurations could appear saved successfully.
- Added explicit1–65535 service-port validation with an actionable message, preserving absent/default and valid custom ports. No URL rewriting or origin-binding change.
- Added boundary/exact-endpoint/origin tests for1,443,8443,65535;0,65536,99999 now fail both direct validation and analysis before HTTP (zero requests). Full offline suite and diff check passed. No network or actual credentials used.
- Batch15 universal unsigned arm64/x86_64 build, lipo verification and plist lint passed. App not launched.

## Batch 16: distinguish unavailable notebook from empty notebook
- Reviewed exact-result reuse: configuration/origin validation precedes cache lookup, settings/key changes clear reuse, and cancelled generations cannot publish/cache. No new defect established.
- UI source audit found corrupted/unreadable notebook loads showed the load error above but still rendered `尚无收藏。` in the body. Updated the existing empty-selection branch to show an unavailable/preserved-file/backup message when loadError exists; genuinely empty notebooks retain the old text.
- No storage/schema/selection behavior change and no mirrored copy-only test added. Existing corruption/loadError tests remain applicable. Unsigned universal arm64/x86_64 build, lipo/plist and diff checks passed. No app launch.

## Batch 17: blank model response classification
- Added mock HTTP cases with message.content empty, ASCII whitespace and Unicode whitespace. Before the fix the suite failed `blank model content uses the empty-result guidance`: the parser reported format failure instead of its existing empty-result error.
- Added a nonempty condition to the existing trimmed-content guard. Nonempty malformed JSON remains a format error; missing choices retains the existing empty-result path. No schema relaxation, body echo or retry behavior change.
- Complete offline suite and diff check passed after the fix.
- Batch17 unsigned universal arm64/x86_64 build, lipo and plist checks passed. App not launched.

## Batch 18: synthetic notebook scale measurement
- Used temporary complete learning records with four contextual vocabulary entries and a public synthetic English sentence. No user notebook accessed. Tested1000 and10000 records, with load, save, delete and final reopen/count verification.
- Single local unoptimized measurements:1000 records/685001 bytes load0.012s save0.017s delete0.010s;10000/6850001 bytes load0.062s save0.069s delete0.063s. These sample storage timings do not establish full UI responsiveness, dropdown usability, disk/host generality or provider performance.
- No storage bottleneck established by this sample; no speculative async/migration rewrite. No product edits, so batch17 tests/build remain applicable.
- Known remaining storage boundary: observed-change guard does not serialize simultaneous cooperating processes between comparison and atomic replacement. A future offline coordination experiment may evaluate a local fix before any production change; current contract makes no locking claim.

## Batch 19: isolated cross-process coordination experiment
- Read installed Foundation NSFileCoordinator header guidance. Ordinary atomic content updates should use empty writing options, not forReplacing; synchronous coordination can wait on other writers/presenters.
- Bounded temporary-file two-process experiment forced both stale snapshots before commit. Plain comparison+atomic write: A=SAVED,B=SAVED,final=A (lost B). Coordinated accessor: A=SAVED,B=CONFLICT,final=A. Worker source and reproduction/decision notes preserved under research/.
- No production locking added: current save paths run on main; a direct synchronous wrapper would introduce waits on other processes/presenters. Off-main coordination would need a deliberate ownership/publication design and should not be smuggled in as a small locking patch. Current observed-change contract remains unchanged and explicitly limited.
- No user files, application activation, AX/clipboard, credentials or network involved. No production edits or new full-suite/build rerun needed.

## Batch 20: pre-HTTP input validation regression strength
- AX adapter audit found CF type guards before native casts, bounded marker/range reads and UTF-16 equality checks; no new demonstrated adapter defect. No actual AX calls.
- Existing oversized-source test accepted any error except its success sentinel; a guard regression could send text and pass by failing later on HTTP/response validation. Replaced it with specific local-error assertions and a zero-request counter, covering empty/ASCII/Unicode whitespace source,20001-character source and empty/whitespace keys.
- Complete offline suite passed. Mutation check in a temporary source copy removed only the pre-HTTP size guard: the strengthened test failed at the expected local-validation assertion. Mutant never touched production sources and mock transport prevented real networking.
- No production edits, no additional build needed; batch17 universal build remains applicable. Diff check passed.

## Batch 21: interim acceptance/evidence review
- Added review.md to map delivered behaviors to current tests/build evidence and their limits. This separates offline/source proofs from unperformed hardware/AX/provider/UI acceptance and preserves the concurrent-writer, dotted-term and Swift6 migration boundaries.
- Rechecked current diff inventory: five existing production Swift sources, three existing regression suites, two evaluation documents and two macOS spec documents; task evidence is separate. No unrelated source files introduced.
- No product/test edits and no redundant verification rerun; latest existing suite/build remain applicable. Work window is not complete.

## Batch 22: capture-limit troubleshooting guidance
- Source review confirmed AX extraction rejects over-limit selections before controller analysis. The generic no-text popup only advised PDF retry/copy and did not mention empty/overlong selections, leaving ordinary long selections without an actionable hint.
- Updated existing no-text/AX-trusted status to suggest checking nonempty selection and shortening it, retaining the PDF shortcut/copy option. Synchronized INSTALL FAQ; no claim that a particular failure is proven to be caused by size, and no automatic truncation/send fallback added.
- Copy-only change: existing bounds, no-AXValue and origin-router tests remain applicable; no mirrored text assertion added. Diff check passed.
- Batch22 unsigned universal arm64/x86_64 build with lipo/plist checks passed. No app launch.

## Batch 23: preserve an open settings draft
- Source confirmed showSettings unconditionally reloaded stored fields and blanked typed key/status on every invocation, even if the same window was already open.
- Gate draft initialization on neither visible nor miniaturized; repeated show preserves unsaved endpoint/model/key. Shared window presenter explicitly restores a miniaturized window before ordering it front, so preserving a minimized draft does not leave the requested window minimized.
- Existing save and close key clearing remain; no saved key prefill, credential file access, provider binding or persistence changes. No trivial Boolean-policy/mirrored test added; source lifecycle reviewed and unsigned universal arm64/x86_64 build with lipo/plist plus diff checks passed. Real window interaction unperformed under foreground constraint.

## Batch 24: ellipsis provenance boundaries
- New valid prose regression `Time passed...inexorably.` failed before the fix with the live vocabulary-source error. Any preceding period was treated as a technical-name prefix.
- Exactly three ASCII periods now terminate a token; Unicode ellipsis still works. Single-dot .NET/System.NET protection remains; four periods before NET cannot drop its leading technical dot, while full .NET after an ellipsis is accepted. Expressions share the corrected boundary. Isolated dotted-query classification is unchanged.
- Complete offline suite and unsigned universal build passed; diff check passed. Followed trellis-break-loop with retrospective and actual macOS spec update. The differential oracle's shared boundary predicate could not prove prose validity; paired semantic examples now cover that gap.

## Batch 25: static bundle/dependency inspection
- Inspected actual latest universal executable with otool-L for both architectures: imported libraries use /System/Library or /usr/lib paths; no developer-machine or project-local dependency path observed.
- vtool shows minos13.0 for both arm64/x86_64 slices. This is metadata evidence, not an OS13/Intel runtime claim.
- Exact bundle allowlist check found only executable, Info.plist, LICENSE and PRIVACY.md; no symlinks or runtime data. Executable name/mode and deployment metadata agree, and bundled public resource bytes equal repository originals.
- No product changes or app launch. Diff check passed.
- Next concrete usability candidate: after a damaged/external-change notebook is repaired, the existing store has no explicit reload action, so users must restart the whole app (losing the current unsaved analysis). Evaluate a small explicit read-only reload action/button, preserving old entries and blocking writes on reload failure, without async/schema/locking changes.

## Batch 26: explicit notebook recovery without restart
- Added NotebookStore.reload and a native explicit reload button. Previously store loadError/snapshot could only be refreshed by reconstructing the store/restarting the app; showNotebook only refreshed cached UI.
- Initial load reuses the same read path. Successful reload decodes before publishing list/snapshot and clears the error; failed reload keeps prior readable IDs/snapshot, preserves damaged disk bytes and blocks writes. Missing-file reload is an explicit empty snapshot without recreation. No automatic reload/merge/schema or concurrency model change.
- External-change error now points to My Favorites reload rather than whole-app restart. Controller action refreshes the existing UUID picker and never touches current unsaved analysis. INSTALL recovery guidance synchronized.
- Full offline suite passed; then added a damaged-byte preservation assertion and recompiled/re-ran Services successfully. Recovery tests include external additions, failed-read retention/write block, repair, safe later deletion, missing file and historical recovery without rewrite. No actual user notebook, key, UI or network access. Diff check passed.
- Batch26 unsigned universal arm64/x86_64 build with lipo/plist checks passed. Native reload button interaction remains unperformed; no app launch.

## Batch 27: notebook delete availability
- Reviewed reload UI state: failed reload retained readable rows while writes were blocked, but delete remained visually enabled; empty selection deletion was a silent no-op.
- Retained a reference to the existing native delete control and recompute enabled state from UUID-resolved selection plus nil loadError in selectFavorite, which is also called after list refresh/reload/delete. Initial control is disabled. No storage or deletion semantics changed.
- No mirrored Boolean-policy test added. Existing identity/load-error/recovery regressions remain applicable; universal unsigned arm64/x86_64 build, lipo/plist and diff checks passed. Native control interaction remains unverified; no app launch.

## Batch 28: canonical Unicode source forms
- Temporary harness showed visually identical composed/decomposed résumé/café rejected in both directions by literal source matching. Wrong/missing accents were also rejected as intended.
- Extended the existing comparison-only whitespace helper to comparisonForm: canonical composition (NFC) plus compact whitespace. Both source and candidate use it; literal/case matching and punctuation/inflection boundaries remain. No selected/request text, returned Analysis fields or history normalization.
- First new positive regression failed before fix. Full offline suite passed after fix, followed by expanded Services checks for isolated queries and missing-vocabulary cases. Tests also retain exact returned candidate UTF-8 bytes and reject removed/changed accents; expressions cover déjà vu both encodings. Universal unsigned build and diff check passed.
- Additional bounded Foundation probe observed no zero-length matches for tested nonempty format-control needles. Soft hyphen is not treated as literal correspondence when omitted; no format-control-removal policy added or claimed.
- Next input-boundary candidate: native AX bounds use UTF-16 units while copied/client/controller text limits use String.count (graphemes). A long combining sequence can be one grapheme but exceed the intended native bound; investigate and reproduce before choosing a consistent bounded policy.

## Batch 29: uniform selected-text length bound
- New invalid-input regression failed before the fix: over-native-bound emoji/combining sequences passed String.count-based AnalysisClient checks and reached mock HTTP. AX extraction already bounded UTF-16 units, so routes disagreed.
- Added one pure SelectedTextLimit.maximumUTF16Units constant; extraction, copied preview, controller and client now use the same20k UTF-16 bound. Controller also rejects whitespace-only selection before config/key reads. No truncation or source/request rewriting.
- Updated five explicit test.sh compile lines for shared source. Full suite passed after over-limit tests, then passed again with exact-boundary Unicode acceptance/restoration and raw-byte checks. Service counters confirm zero HTTP for invalid source/key input. Existing range/marker, NFC/ellipsis, history and persistence tests remain green.
- User error wording now describes text length without incorrectly asserting a grapheme count; INSTALL notes special characters can reach the limit earlier.
- This batch uses task-only build output .build/quality-improvement via the inspected current build script with only its destination assignment substituted. build-isolated.py preserves that workflow; default Probe/build.sh is unchanged. No app launch/install.
- Batch29 task-isolated universal unsigned build passed for both architectures with lipo/plist checks. Build script content/flags were unchanged except output root; app not launched. Helper syntax and test.sh shell syntax passed.

## Batch 30: old Unicode records and resource-check sample
- Temporary6MB synthetic string count sample: ten full UTF-16 counts0.0056s, ten bounded-prefix counts rounded0.0000s. No material current-workflow bottleneck established; no count-helper/guard-order optimization added. This is a primitive microbenchmark, not UI/provider performance evidence.
- Added explicit compatibility regression for records valid under prior grapheme-based limits but over the new raw UTF-16 selection bound: historical missing-field emoji record and complete combining-mark record. Both open/reload without rewrite, coexist with a new favorite, and retain source/model UTF-8 bytes and IDs after later save/reopen.
- Complete offline suite passed. Added brief English rationale comments to new test phases (transport counters, snapshot/reload, byte equality); no production edits and no additional build required. Diff check passed.

## Batch 31: settings/notebook/analysis lifecycle review
- Reviewed settings save/failure/close and repeated presentation, explicit notebook reload/UUID selection/delete, and analysis completion/error cancellation guards against current source. No new demonstrated defect found; failed settings saves retain the draft, successful save/close clear typed keys, reload does not touch currentSource/currentAnalysis, and asynchronous result/error publication remains behind generation/cancellation checks.
- Reviewed clipboard transaction source/version checks and cleanup path using source only; no native adapter instantiated. OS writer attribution and compare/restore limitations remain unchanged.
- No source/test edits, no repeated build/test run without a changed behavior. Current full-suite batch30 and isolated universal build batch29 evidence remain applicable. Diff check passed.

## Batch 32: request data boundary regression
- Strengthened the existing serialized-request success case with quotes/newlines, a synthetic role/content object, decomposed accented text and an emoji. The fake HTTP handler decodes both JSON layers and requires two fixed message roles, exactly one source_text member and exact original UTF-8 source bytes. It also checks that the synthetic key is absent from the body while the authorization-header assertion remains.
- Services recompiled and passed with its existing response, lifecycle, notebook and zero-request checks. No production edits or additional app build. This checks request structure and byte preservation, not whether an actual model resists prompt injection. Latest complete offline suite remains batch30; expanded Services passed batch32. Diff check passed.

## Batch 33: provider response format boundaries
- Added mock HTTP cases for plain JSON, surrounding whitespace, unlabelled fences and JSON fences using LF/CRLF/CR line endings. All decode to the same validated Analysis. Added missing-fence, trailing-text and leading-text rejection checks with fixed format errors and no synthetic private prefix/tail echoed.
- Services recompiled and passed. No parser defect found and no production changes/build. Full offline suite batch30 remains applicable to unchanged production code; expanded Services batch33 passed. Diff check passed.

## Batch 34: cancellation and popup ownership review
- Traced capture worker permit checks, main-thread generation checks, deferred pressure handoff and browser-copy task completion into PopupDismissalState. Old completions cannot clear a newer pending generation; controller invalidation cancels the shared permit and task handles. Existing active/queued fake AX tests cover discard and zero obsolete operations. No new defect established.
- Reviewed popup show versus refresh paths and monitor cleanup: network display refreshes geometry without ordering the panel front; explicit show owns presentation, dismissal calls controller invalidation, and deinit removes both monitor handles. No native windows/events/AX were created during this review.
- No source/test edits or redundant test/build execution; current evidence remains full suite batch30, expanded Services batch33, task-isolated universal build batch29. Diff check passed.

## Batch 35: native control accessibility names
- Settings endpoint/model/secure-key fields and notebook/diagnostic pickers had no explicit accessibility labels or programmatic caption association in source. Added five fixed purpose labels using existing public AppKit API; no entered values/keys are put in metadata, and NSSecureTextField remains unchanged. No routing, selection, provider or persistence behavior changed.
- No mirrored label-value test added. Task-isolated unsigned arm64/x86_64 build with lipo/plist checks passed; default build output untouched. Existing full suite batch30 and expanded Services batch33 cover unchanged backend/policy paths. Diff check passed. No app launch or VoiceOver/real AX inspection; actual spoken labels remain unverified.

## Batch 36: command policy review and native acceptance preparation
- Reviewed registered-hotkey ownership, process/window identities, preview analysis routing and first-use policy against existing tests. No new demonstrated defect; registered commands do not observe ordinary keyboard input, manual/scoped/copied paths retain their offline/confirmation behavior, and partial saved setup remains quiet on upgrades. No runtime registration or user preferences inspected.
- Added explicit deferred native acceptance steps to review.md so compiler/pure-policy evidence is not mistaken for physical/VoiceOver/provider verification. This is a future checklist, not work executed or a request to interrupt the user now.
- No source/test changes or repeated checks beyond diff whitespace. Product/build evidence remains batch35, expanded Services batch33 and full offline suite batch30. Final commit confirmation gate remains pending until final reviewed batch; no stage/commit/push.

## Batch 37: synthetic geometry invariant sample
- Source review of popup sizing/scrolling and existing multi-monitor tests found no demonstrated new defect. Ran an isolated temporary harness against production PopupGeometry for20000 deterministic generated single-screen configurations: full widths300–4299, heights240–2239, positive/negative origins, visible vertical inset0–59, anchors in the full screen and content heights0–9999. LCG seed0x53454C454354.
- Every resulting frame stayed inside the visible frame inset12 and had positive width/height bounded by420/520. This is a synthetic containment/dimension check, not real multi-screen/window rendering evidence. Existing adjacent/negative-screen policy cases remain in the normal suite. Temporary harness removed automatically; no app/screen state read.
- No source/test edits or extra build. Current app build batch35, Services batch33 and full suite batch30 remain applicable; diff check passed. Avoid extending geometry fuzzing without a concrete new concern.

## Batch 38: discard selection results that finish after deadline
- Found and reproduced a deadline gap: SelectionExtraction checked time before issuing an operation but accepted text returned after expiry, and a late role lookup could still produce a successful result with unknown role. The first fake-clock regression failed before the fix. Root cause: starting within a budget was mistaken for completing within it.
- Added post-operation deadline validation and a final check after metadata; SelectionReader also checks NativeSelectionAccess's existing1.5s deadline, which starts before focus discovery. No larger budgets, native interruption, new AX requests or input monitoring. Late data is rejected rather than published; OS scheduling/in-flight calls are not claimed to stop exactly at the deadline.
- Final fake adapter tests advance time during selected-text or role reads (not by counting clock calls), require no selection and no subsequent AX operations. Full offline suite passed, then the final refined Selection test independently recompiled/passed. Task-isolated unsigned universal build with lipo/plist checks passed. No native AX/app launch. Diff check passed.

## Batch 39: public data-flow documentation consistency
- Compared README, PRIVACY and INSTALL claims with current source routes, URLSession configuration, local storage writes and preference keys. Default AX versus opt-in copied preview, explicit analysis confirmation, diagnostic offline behavior, manual favorites, local plaintext key permissions and cancellation limits remain accurately distinguished. No new data collection/logging or implicit history migration was introduced by this task.
- Explicit reload is documented in INSTALL; it does not add storage categories or server transfer, so no privacy-policy rewrite/date churn was needed. No user files/preferences, credentials, clipboard or real network were read. No product/docs edits or redundant suite/build run.
- Diff check passed. Latest full offline suite/universal build38 remain the current evidence.

## Batch 40: copy preparation boundary follow-up
- Reviewed the remaining copy preparation/window validation/targeted shortcut flow after the selection deadline fix. The release wait is an explicitly bounded polling stage, followed by task/permit/source checks; queued posting rechecks permit/process/window before key-down, and key-up cleanup remains unconditional after down. Clipboard transaction observes the copied version before cancellation cleanup. No new defect demonstrated or change to those distinct budgets.
- Existing fake-poster tests cover pre-start/pre-post cancellation, key-up creation failure, exact original-PID down/up and cancellation after down. No reason to repeat them unchanged or add a native adapter test under the foreground constraint. No actual mouse state, AX/window, clipboard or browser accessed.
- No source/test edits or extra build; current complete suite/universal build38 remain applicable. Diff check passed.

## Batch 41: mixed Unicode source-span robustness sample
- Temporary harness exercised production Analysis.validated for4000 deterministic mixed Unicode candidates (Latin/composed/decomposed accents, stacked marks, Greek/Cyrillic/CJK, ZWJ emoji, flags, digits and connectors). LCG seed0x554E49434F4445; candidate lengths1–8 atoms. Source pairs a prefixed/suffixed occurrence with a later complete span and alternates NFC/NFD source composition.
- All full-span cases validated without crashes, and returned vocabulary/expression UTF-8 stayed exactly equal to the original candidate bytes. No source/result rewriting or product changes. This tests structural matching robustness, not English word quality, idiomaticity or translation. Temporary harness removed automatically.
- Current full suite/universal build38 remain applicable; diff check passed. No reason to expand random Unicode sampling further without a concrete issue.

## Batch 42: cumulative integration review
- Rechecked cumulative production boundary and task manifests after later patches: shared UTF-16 constant is present in all five affected standalone compiler inputs; build wildcard already includes it; notebook publishes entries/snapshot only after successful decode/write; both popup monitors use the shared all-button mask. No new mismatch or integration defect found.
- Context manifest paths exist and evaluation fixture JSON parses. All current dirty paths are recognized task changes, including the new pure helper and task evidence/research; no staging or commit occurred. Final review/confirmation still waits for the end of the authorized window.
- No source/test changes and no repeated unchanged suite/build. Full suite plus refined Selection regression and task-isolated universal build38 remain the latest integrated evidence. Diff check passed.

## Batch 43: isolate background test artifacts
- Default Probe/test.sh writes binaries/caches under .build/tests. Added task-only test-isolated.py, which reads the current test script and changes only its output assignment to .build/quality-improvement-tests. It fails if the expected assignment changes. Product scripts unchanged this batch.
- build-isolated.py now parses --skip-tests before work and otherwise runs isolated tests separately, then invokes the original unsigned build with --skip-tests. Original build script transformation remains output-root only.
- Full suite passed from fresh task-only output; before/after default .build/tests file size+mtime snapshots were identical. Both helper syntax checks passed. No product changes/app launch; latest universal build remains38. Diff check passed. Observed artifact equality does not establish general filesystem race exclusion.

## Batch 44: regression assertion review
- Reviewed local-input/invalid-port, notebook failure/reload and late-selection assertions for false-pass paths. Input cases require a specific local message plus zero requests; notebook cases check disk/memory preservation and later retry; fake-clock tests advance during actual fake operations and require no late selection/further calls. No new assertion defect found.
- No product/test changes or repeated suite/build. Full isolated suite43 and unsigned universal build38 remain current. Diff check passed.

## Batch 45: nonblocking lock alternative research
- Investigated a distinct alternative to waiting NSFileCoordinator: installed SDK LOCK_NB and an isolated two-process stable-sidecar flock worker. Both normal close and killed-holder cases rejected contention immediately, retained exclusion across data inode replacement, rejected a later stale snapshot and accepted a fresh writer. Local contended syscall samples8–10 microseconds are not UI/general performance guarantees.
- Saved worker and reproduction/limitations under research/nonblocking-lock*. No production edits; current notebook still has compare/write race. Any extension needs actual store regressions, permanent sidecar lifecycle/error design and explicit cooperating-writer limitation. No synchronous lock acquisition wait, user path access, app launch or network. Full suite43/build38 remain applicable. Diff check passed.

## Batch 46: nonblocking cooperating notebook writes
- Added a deterministic separate-process regression against actual NotebookStore: an external fixture holds the stable sidecar. Before the fix, store save succeeded and the test failed with "store mutated while another process held its lock". Parent cleanup terminates leftovers; child lifetime is bounded5s. Only temporary fixtures.
- NotebookStore.persist now creates/opens an empty permanent sibling .lock (mode0600, close-on-exec), tries flock LOCK_EX|LOCK_NB once, and holds it through disk comparison/encode/atomic replacement/memory publication. Contention reports a fixed manual reload/retry error. Defer closes ownership on every path; sidecar is never unlinked. Older/uncooperative programs or sidecar replacement remain outside exclusion; IO retains its synchronous costs. No ownership wait, NSFileCoordinator, automatic retry, schema or async migration.
- New NotebookConcurrency suite requires busy save/delete without disk/ID changes, successful post-release save/delete, stable empty lock inode, lock-open failure preserving absent notebook/memory and later recovery. Existing real filesystem write/read errors, stale snapshots/reload/history all passed in the complete isolated suite. Test compiler entry added.
- Updated design/spec/review plus auxiliary-file privacy disclosure and busy guidance. Task-only unsigned universal arm64/x86_64 build/lipo/plist checks passed after code/docs; diff check passed. No user notebook/credential/AX/clipboard or UI access.

## Batch 47: simultaneous actual-store writer pairs
- Extended NotebookConcurrency with bounded child --save mode: both real NotebookStore instances load before a release barrier, then attempt the same notebook concurrently. Four independent pairs each required one SAVED and one explicit contention/stale REJECTED outcome, clean worker exits, and a reopened file containing the original UUID plus exactly the acknowledged winner. No arbitrary IO failure is accepted as the losing result.
- Reused one worker-launch helper for held-lock and save workers. Child waits and parent cleanup stay bounded on private temporary fixtures. Expanded NotebookConcurrency recompiled/passed alongside held-lock/open-failure/retry cases. No product changes or redundant app build/full-suite rerun. Full isolated suite46 and universal build46 remain current; diff check passed.

## Batch 48: write-lock lifecycle and read-only boundary
- Reviewed ownership/error paths: corrupt-load guard precedes directory/lock setup; successfully opened descriptors close via defer on busy/comparison/encode/write errors; lock spans data/memory publication. Open/reload do not enter persist. No new product defect found.
- Added actual-filesystem checks that open+reload preserve existing JSON bytes and create no sidecar on a read-only path, and reload succeeds while another process holds write ownership. Expanded NotebookConcurrency recompiled/passed with existing holder/pair/retry cases. A final rationale comment only followed the run. No product edit or app build. Full suite46/build46 remain current; diff check passed.

## Batch 49: current task artifact static acceptance
- Inspected latest task-only build46 app: exact four-file allowlist (Info.plist, executable, LICENSE, PRIVACY), no symlinks, expected executable name/mode, bundled public resources byte-identical to current repository documents. No runtime test/research/lock artifacts in the bundle.
- Both arm64/x86_64 load commands reference only /System/Library or /usr/lib dependencies and minos13.0. This is static compatibility metadata, not actual macOS13/Intel execution. No app launch, signing, installation or release. Diff check passed; no code changes or repeated build/test.
- Executable SHA256:2d72130be6abf4e5d6f27f9dab89030ddeb657a311fa7763fbc8d4a197d03eaf. Source-set fingerprint (sorted Swift paths, NUL, raw bytes, NUL):adedf93a323d555e02942e673d4033a69b37ca59adc7d1428f3008b561c94113. Evidence read at2026-12-08T18:05:15Z; later source/resource edits require fresh build/evidence.

## Batch 50: pre-entry cancellation request boundary
- Added a deterministic already-cancelled-task client regression. The task cancels itself before AnalysisClient entry, avoiding parent/child scheduling races; only cancellation errors are accepted, and the mock HTTP counter must stay zero. Existing in-flight cancellation test remains separate.
- Services recompiled/passed with this case and all its local-input/persistence/response checks. No production change or repeated app build. This proves the offline entry boundary, not retraction of requests already received by a real service. Full suite46, expanded NotebookConcurrency48 and app build46/static bundle49 remain current. Diff check passed.

## Batch 51: draft final work-commit grouping
- Prepared commit-plan.md from recognized dirty paths and recent conventional commit style. Backend interfaces/tests/compiler inputs are grouped before dependent native UI/spec changes; task evidence is separate. No unrecognized dirty files observed, no staging/commit/push or early approval prompt.
- Draft remains subject to final diff at the deadline. Archive/journal bookkeeping and task-helper paths after archive need final workflow reconciliation; task stays in progress. No product/test edits or repeated checks.

## Batch 52: commit snapshot dependency validation
- Reconstructed HEAD's Probe/public resources in a private temporary source snapshot and overlaid the draft backend group. Its full offline suite passed. Whole-app host typecheck initially hit a Swift compiler duplicate-module/cache crash because the harness mixed /var and /private/var cache paths. Recreated only the typecheck snapshot with resolved physical paths and a distinct cache; typecheck passed. Temporary snapshots removed. No working-tree/app changes or new system settings.
- Source review found a behavior dependency despite compile compatibility: new notebook error guidance references the new native reload button. Updated draft plan to keep all product code/tests/docs/specs in one coherent work commit, then task evidence separately. No approval requested early, no stage/commit/push. Current final product evidence remains full suite46/build46 plus expanded tests48/50 and static artifact49.

## Batch 53: semantic evaluation coverage
- Added three public synthetic manual-evaluation cases absent from the original set: not-all partial negation without inventing a positive result, context-free sanction ambiguity, and took the harsh criticism in stride requiring the intervening source span when that idiom is selected. Candidate words remain review hints, not mandatory answers/official CET membership.
- JSON shape/unique IDs/candidate source-presence checks passed; schemaVersion remains1. README explicitly marks the added cases unevaluated and preserves historical report case sets/denominators. No provider call, product prompt/schema/runtime change, app build or redundant backend tests. Diff check passed. Current source/build fingerprints49 remain applicable.

## Batch 54: evaluation/live-validator alignment
- Temporary offline harness decoded the public fixture set and passed all12 nonempty cases through actual Analysis.validated(source:) with synthetic explanatory fields, candidate vocabulary and the documented turned-the-tide/intervening-idiom spans. This catches fixture/client source-form conflicts, not meaning/difficulty/translation quality. Empty input remains a separately tested client preflight case.
- All structural/source checks passed. No model/network, product edit, repeated suite/build or retained harness. Historical reports remain unchanged. Diff check passed; app source/resource evidence49 remains applicable.

## Batch 55: single-line key preflight
- Reproduced a synthetic key containing an internal newline reaching mock HTTP: the new specific local-error regression failed with HTTP attempts1. No real key or service was used.
- Added pure AIConfiguration.validateKey shared by AnalysisClient before header/HTTP and nonempty settings keys before saveBound. Reject empty/multiline values with fixed redacted guidance; keep blank-field retain behavior and existing outer trim, preserve accepted key bytes, do not migrate/read/rewrite saved credentials. CR/LF/CRLF/U+2028 cases require local newline guidance and zero requests. Settings ordering was reviewed and whole-app compiled; no native field interaction.
- Complete isolated suite passed; then expanded key-redaction assertion and reran Services successfully. Task-only unsigned universal build passed. New artifact four-file/resource/no-symlink/system-dependency/minos13.0 checks passed for both slices. No app launch/paid request. Diff check passed. Source changes supersede prior artifact49 fingerprints.
- New executable SHA256:f073c464f3a2dd76233c9de779f16a417dffabfcacf01313dd337329f1e813c2. Source-set SHA256:cf06ce6d3741bd067d97ebda543a00f160901277a0ba268ce7b5a050962b292c.

## Batch 56: consumer-boundary retrospective
- Applied trellis-break-loop analysis to the reproduced newline-key gap. Captured the direct mock-request evidence, shared-entry validation ownership, privacy checks and unchanged legacy behavior. Related already-fixed port/unit/deadline/snapshot issues are distinct concrete contracts, not grounds for a generic framework.
- Corrected the shared guide's overly broad "validate once" advice: independent settings/client entry points share one policy owner before effects; internal paths need no blanket duplicate checks. Added domain-backed review examples and curated the guide into task context manifests. New retrospective saved; draft commit plan now includes the shared guide (22 product paths) and task record.
- No product/test changes, build or redundant suite rerun. No template tree exists in this app; final commit gate takes precedence over skill's generic immediate spec-commit step. Diff check passed.

## Batch 57: credential validation ordering review
- Rechecked settings ordering after the new shared key rule: URL validation and nonempty-key validation precede saveBound, origin/config writes and field clearing; blank same-origin retention remains unchanged, cross-origin blank input still fails. Client validation remains before header/HTTP construction. No credential file or preferences were inspected.
- No new defect/product/test changes or repeated build/suite. Latest integrated suite/build/static artifact55 remain applicable; diff check passed. Native field presentation remains separately unverified.

## Batch 58: worktree/plan/artifact coverage checkpoint
- Compared all porcelain dirty paths (including recursively listed untracked task records) against the draft file lists: exact coverage, no unrecognized/staged/deleted paths. Current production source-set and task executable SHA256 match accepted batch55 evidence. No app execution or user data read.
- No new product/test changes, repeated suite/build or early commit. Final approval/reconciliation still waits for the original deadline. Diff check passed.

## Batch 59: local links and unreleased guidance boundary
- Changed Markdown/task records had nine resolvable local link targets; no external URL was opened or verified. No broken local target found.
- Documentation review found new reload/conflict/input FAQ guidance lacked a clear unpublished-candidate label. Added INSTALL applicability text: this task has not published a package, downloaded versions follow their release records, and versions without reload use backup/repair then restart. This prevents new-control instructions being mistaken for already-shipped behavior. No runtime/resource change or app rebuild needed (INSTALL is not bundled). Diff check passed.

## Batch 60: reject ambiguous notebook UUIDs
- Actual temporary-file reproduction loaded two distinct records with one UUID without error, then one ID deletion removed both. Added a regression requiring duplicate-ID initial load rejection; it failed before the fix. A local test-variable name collision was corrected before running that regression.
- reload now checks UUID uniqueness after decode and before entries/snapshot publication. Duplicate identities reuse existing loadError/write-block and last-readable retention. No silent deduplication, ID regeneration, source/model validation or history rewrite. Valid unique historical entries remain unchanged.
- Regression covers initial rejection, post-load retained IDs, blocked deletion with duplicate disk bytes preserved, explicit repair/reload and later safe deletion. Full isolated suite and task-only unsigned universal build passed. Fresh bundle allowlist/resources/system deps/minos13 checks passed; no UI/real data/network. Diff check passed.
- New executable SHA256:0d3823ce145d9ddbe3e21e010639872548daa27174ef6e0a6ec3fda527275ed2. Source-set SHA256:8e787d2690ebbc6d29de6be6d8225fb7887ad4dec6c002102f040b3638401faf. Supersedes batch55 artifact fingerprints.

## Batch 61: collection identity contract capture
- Extended the consumer-boundary retrospective/shared guide with the reproduced duplicate-UUID failure: typed decoding does not prove collection uniqueness, while selection/deletion rely on it. Prevention remains narrow storage validation plus repairable-file preservation, not implicit history migration or a new generic framework.
- No runtime/test changes or repeated build/suite. Full suite/build/static artifact60 remain current; final commit gate and native/provider limits unchanged. Diff check passed.

## Batch 62: pre-deadline full-scope review
- get_context reports one repository, with macos as the changed runtime layer and shared guides for the cross-layer note. Revisited applicable macOS quality requirements and the PRD/evidence matrix across source matching, transport preflight, native state, storage identity/ownership and historical compatibility. No new violation found. Backend/frontend runtime layers are untouched.
- Full isolated suite, unsigned universal build and static artifact60 remain applicable; no unchanged suite/build rerun. Hardware/AX/provider/VoiceOver/actual old-OS/Intel checks stay explicitly unperformed under user constraints. No early completion, bookkeeping, staging or commit. Final review/verification remains due at the original deadline.

## Final verification and handoff (2026-12-08T20:36:59.843128+00:00)
- Original window ended at2026-12-08T20:20:06Z; no more continuation scheduled. Final complete isolated suite passed, including current cross-process, UUID repair, single-line key/privacy and cancellation checks.
- Final source-set/executable fingerprints match build60; resources/allowlist/symlinks match accepted artifact. No source/resource change requiring another build. Context/fixture/helper syntax checks passed.
- Replaced task helper fixed parent-depth root discovery with nearest repository markers. Mocked active and archive/month/task layouts verified isolated test/default-build/skip-build orchestration without actually archiving or building. This is final reproducibility cleanup, not new runtime development.
- Read finish-work and workflow3.4–3.5. Current task has uncommitted work and was never PR-backed; archive's supported skip-branch-validation option handles accurate main/base-main metadata after work commits. No branch changes, stage/commit/archive/journal writes performed. Two unrelated active tasks remain untouched.
- Prepared concrete journal draft and final file-list plan. Commit/archive/journal remain behind the required one-shot commit confirmation. Task is verified but not falsely marked archived/fully wrapped.

## Approved local finalization
- User replied “行” to the final two-work-commit and archive/journal plan. Product commit:bdc79cc9c6f0153ff306f8810b132c923e175e3e. Runtime fingerprint still matches accepted build60; no repeated tests required for unchanged source.
- Evidence commit follows; then only this never-PR-backed task is archived with the supported metadata-validation exception, followed by journal recording using real work hashes. No push, app launch or unrelated task change is part of approval. Final git history/journal report actual outcomes.
