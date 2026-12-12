# Eight-hour learning feature improvements

User authorized autonomous implementation on 2026-12-12, with no questions, including local approval gates. New window: 2026-12-12T03:13:37Z to 2026-12-12T11:13:37Z. Prior December 8 task is complete.

## Goal
Make saved learning material easier to retrieve and actively review. Implement features sequentially after source inspection, with offline evidence and small compatible changes.

## Constraints
Strict background only: no app/browser UI, activation, actual AX/clipboard/credentials, paid/live APIs, publication or push. Use nice10 isolated offline checks. Preserve historical notebook bytes unless an explicit product save/delete action runs. Do not rewrite schemas for search.

## First deliverable: favorites search
Search original source and existing learning fields with Unicode-aware case-insensitive literal substring matching. Whitespace-only query shows all. Search is local, retains source order/IDs and never writes or sends data. Show filtered/total counts and distinct no-match state. Select/delete targets remain UUID-bound to the visible results. Reload retains query and remains explicit.

## Candidate order
1. Favorites retrieval/search.
2. Active recall practice from saved originals, with an explicit answer reveal and navigation; avoid invented spaced-repetition promises.
3. Review evidence and choose further useful features based on actual code limitations (for example portable export), without forcing changes.

## Acceptance
Meaningful pure-policy and temp-file regressions, full isolated offline suite and unsigned universal compile after product changes. Native interaction/provider/model quality remain separately unverified. Record decisions, validation and limitations. At deadline verify, summarize and stop scheduling; never claim eight hours finished early.

## Active recall acceptance
An explicit action starts a practice round from current search results, beginning at the selected visible favorite. Show original text without translation/analysis until reveal; bounded previous/next navigation resets reveal. Show position/total and honest snapshot instructions. Close ends the in-memory round. Empty or unreadable favorites cannot start. Existing legacy analyses show their original missing-section notices on reveal. No review history, scores, scheduling, AI or automatic writes.

## Portable local export acceptance
Explicitly export current filtered favorites to a user-chosen UTF8 .txt file. Include original source, saved learning sections and record date/UUID in visible order; preserve legacy notices, Unicode and literal punctuation. This is readable study material, not a machine-restorable database backup. No credential/config access, AI, clipboard or notebook mutation. Empty/load-error collections cannot export; cancel writes nothing. Disk failure gives a fixed actionable message without reopening windows. Use the snapshot taken when the save action starts; prevent overlapping exports and perform serialization/write off main.

## Contextual vocabulary recall acceptance
Choose sentence or vocabulary practice before starting a new round. Vocabulary cards use only saved nonblank word/POS/meaning entries, in record and vocabulary order, one card per entry; keep separate contextual meanings, including repeated words across records. Show the saved word and unchanged original context first; reveal only that word's POS and saved meaning. Do not reveal other words' answers. Missing/empty/blank historical vocabulary yields no cards, with clear UI guidance to switch to sentence mode. No live revalidation, normalization, invented data, deduplication, schema changes or progress persistence. Starting record UUID picks its first eligible word, otherwise first available card. Existing sentence practice behavior remains unchanged.

## Saved expression recall acceptance
Add expression mode to the same explicit practice picker. Cards use saved phrase/meaning/usage/example in record/expression order, one per usable expression, with original context. Hide meaning/usage/example until reveal, then show only that expression. Retain repeated expressions by context and selected-record start/fallback. Old records must show the existing historical-expression qualification; do not assert that old data is a fixed collocation or revalidate/rewrite it. Skip cards with any blank required field for card eligibility; no eligible cards explains switching to sentence mode. Existing sentence/word behavior and displayed/exported analysis formatting remain unchanged.

## In-memory re-practice marks acceptance
After revealing an answer, explicitly mark or unmark that exact card for another round. Marks survive navigation within this round; one word/expression is independent of other cards sharing its record UUID. Show marked count. Explicit marked-only action creates a new round in original card order, at first card with answers hidden and marks cleared. No marks means no marked round. The new round replaces the old only on explicit action; a fresh normal round or closing clears marks. No automatic repetition, grades, mastery claims, disk writes or persistent scheduling.

## Shuffle-and-restart acceptance
An explicit optional action creates a shuffled version of the current practice round, including a marked-only subset. Preserve every card and its multiplicity, raw content, source record and mode. Start at index0 with hidden answers and empty marks; leave old round unchanged. Never reorder the notebook or pull extra cards from disk. Production randomness is unfixed; a shuffle can retain the same order. Disable UI action for fewer than two cards. No shuffle statistics or learning-effect claims.

## Background search acceptance
Nonblank favorites filtering runs on one serial utility queue. Superseded/cancelled queued work skips evaluation; obsolete in-flight results never publish. Matching/order/raw bytes remain unchanged. Cancel between records, without claiming interruption within one Foundation match. Completion runs on main only for the latest request. Pending UI clears old results and disables selection/delete/review/export; published visible records supply all result actions, not newer field text. Preserve preferred UUID across pending refreshes. Blank search cancels and immediately publishes all entries. Closing favorites cancels pending work without affecting current analysis or active review. Export completion/cancel updates status/actions without rebuilding current result content. No new IO/provider/persistence/schema or cache/index/result caps.

## Explicit native JSON backup acceptance
Offer study TXT or native JSON backup from an export menu. JSON is the existing SavedAnalysis array with default Codable dates, complete recognized fields/IDs/order and original Unicode/history; no wrapper/schema/migration/config/credentials. Snapshot current published results only; show N/total and tell users to clear search for all records. JSON can be reopened by current NotebookStore; no automatic restore/import/merge. Reject destinations in the resolved application data directory (including case variants/symlink paths) before writing, protecting live notebook/lock/private files. This is conservative path protection, not a sandbox against concurrent filesystem changes. Use the existing save panel/utility queue/cancel/availability flow. Existing TXT remains unchanged.

## Reverse recall acceptance
Choose English-to-meaning (existing default) or meaning-to-English for new rounds in all three modes. Reverse sentence prompts use saved translation only; word/expression prompts use selected saved meaning only, with historical expression qualification retained. Do not add English word/phrase, source context, usage/example or sentence explanation before reveal. Reveal existing English and context without scoring or generating data. Preserve literal saved prompt contents even if a meaning itself contains English. Reverse sentences need nonblank source and translation; missing old sections remain honest. Active rounds freeze direction; marked/shuffled rounds preserve it. No persistence/AI/schema changes.

## Explicit captured-source speech acceptance
A user-operated play/stop control reads the already displayed captured original through the system's installed Alex English voice only. No automatic speech, new text capture, AI/key lookup, other voice/provider fallback, asset download, personal-voice or microphone permission. Missing voice gives fixed guidance. Stop on new source/cancel/dismiss/termination, discard late request events, keep separate speech status from AI state. Tests use a fake engine exclusively; never generate audio during this task. Native audio, pronunciation, VoiceOver and hardware remain unverified.

### Explicit source pronunciation — implemented batch14
User can explicitly play/stop currently displayed selected English through installed system Alex only, with fixed missing-voice guidance. No new capture/AI/config lookup/auto speech/download/audio-file output. Source/cancel/dismiss/termination invalidate playback; late events cannot revive it. Fake-only bounds/raw-text/error/cancellation/token tests and compile validate policy, not physical pronunciation or native delivery.

### Pronunciation during recall — batch15
Explicitly pronounce only current saved sentence/word/phrase. Reverse cards require reveal before pronunciation. Navigation/new round/close stops card playback, with one shared engine and no automatic sound/learning metrics/persistence. Historical overbound text stays readable; cannot start playback.

### Manageable short rounds — batch16
Optional at-most10/20 cards from selected favorite's first eligible card onward, no wrap/backfill; defaultall retains previous complete deck/selected index behavior. Show actual card progress and explain near-end/same-record card semantics. Choices affect next round only; derived marked/shuffle rounds never add excluded cards. No grades/scheduling/progress persistence/search/export or stored data change.

### Explicit additive JSON import — implemented batches17–20
A selected native JSON backup should be previewed with addition/duplicate counts before explicit apply. Keep existing records/order, append new IDs in file order, skip exact duplicates and reject conflicting sameID whole-batch. Stale preview or external file change rejects; no automatic restore, overwrite, ID regeneration/live revalidation. Decode/plan, guarded atomic store commit, bounded protected reader and explicit native preview/apply now implemented. Cancellable preparation prevents late previews/commit after close; no actual user-file/UI access in task.

### Optional chronological favorites display — batch22
Explicit saved/default or time ascending/descending order, stable ties, worker computation/latest identity. No persisted reorder or changed raw fields. Displayed sorted results supply new review and export, current round fixed. Sort selection stays in memory only; blank chronology query also asynchronous.

### Actual reveal coverage — batch23
Display unique explicitly revealed card count separately from position, all-revealed only after every card. No inferred correctness/mastery, timers/spacing or progress persistence. Counts survive current-round navigation only, reset on all fresh/derived rounds/close; past coverage never bypasses hidden answers/reverse audio.

### First-unrevealed navigation — batch24
Explicitly jump to earliest not-yet-revealed card within this round, including earlier gaps from selected starts. No automatic reveal/event increment/deck expansion or mark change. Disable when already there/all covered; stop owned card speech on actual move; old navigation unchanged.

### Explicit normal/slow pronunciation — batch26
Shared in-memory option defaultnormal, lower bounded system parameter for slow. Change stops current request without replay, new explicit play captures preference. No global system settings/persistence/permissions/provider effects or percent-speed/learning-efficacy claims; fake engine and numeric SDK mapping only, no actual audio in task.

### Structured Q/A CSV export — batch27
Explicit current-visible-record export in selected mode/direction, all eligible cards, complete answers; independent of active round/selected ID/short size/marks. Standard two-column UTF8 quoted CSV, literal saved content with fixed headings, bounded50MiB, protected atomic destination. Not native backup or third-party product compatibility claim. No schema/AI/new history or active-session mutation.

### Compact preview labels — batch29
Single-line whitespace-collapsed favorites captions with bounded scalar/grapheme display copy; raw records and protocol length rules unchanged. Same-title rows remain UUID-distinct. No actual native rendering acceptance implied by string/model checks.

## Ordered round repeat — batch31
Explicitly repeat the current immutable card set in its current order, without depending on changed notebook results. Restart clears current position/reveal events/marks and keeps mode/direction/card multiplicity/raw history/short or marked boundaries. Native same-footprint restart menu offers ordered or shuffled repeat; no automatic speech or scheduling, no learning-result claims.

## Native backup consumer-bound alignment — batch34
A successful JSON backup must fit the existing50MiB native importer after complete encoding, including formatting overhead. Over-limit export gives fixed分批 guidance and preserves the target, with no source truncation/schema/decoder-limit change; exact output boundary is accepted. TXT/CSV remain unchanged.

## Explicit current fixed-round CSV save — batch38
An explicit action within current round operations saves exact frozen cards/order/mode/direction, including short/marked-only/permuted subsets, full answers in output only. Protected atomic utility write, shared import/export overlap, cancel choosing on close before invalidating callbacks; accepted frozen writes independent of later rounds. Honest previous-selection status updates summary only. No native UI executed or compatibility/learning-effect claims.

## Optional private self-comparison drafts — batches44–45
An explicit current-round action edits a plain multiline draft for the current card. Keep stores raw text only in this round's memory; Cancel preserves prior draft and empty Keep clears it. Shared source-record IDs must not merge sibling cards. Navigation retains per-card drafts; new/derived rounds and close discard logical draft state. Late editor completion cannot affect a different round/card. Drafts never enter saved prompts/answers, AI, speech, exports or notebook files, and do not reveal, grade or change marks/coverage. Ordinary plaintext is not encrypted/secure input or a secure-memory-erasure promise. Native keyboard, IME, focus and sheet acceptance remain deferred.

## Same-card re-hide acceptance — batch51
After reveal, the existing button explicitly hides the same answer without navigation/restart. Preserve card/round identity, source bytes, private draft, marks and prior unique reveal count; repeated hide and re-reveal do not fabricate or double-count events. Hidden reverse cards cannot pronounce the English answer until another explicit reveal. Stop review-owned playback before hiding, without stopping unrelated source playback. No extra row, saved-history mutation, provider/capture or persistent progress effects. Offline state/no-write checks and unsigned compilation do not constitute native input/audio acceptance.
