# Recall draft assessment — after batch43

## User value and boundary
Current recall is mental/reveal only. An optional explicit place to write one's own recall before checking the saved answer can support self-comparison without automatic correctness/mastery/spacing claims. It must stay in-memory for this round, never affect stored source/analysis, CSV/JSON/TXT output, AI requests or system speech. Batch44 implements the pure model and strips transient state before native CSV save captures; batch45 wires the optional editor (native acceptance deferred).

## Mandatory feasibility checks before edits
- Inspect existing own-application capture exclusion (including force gesture, menu/hotkey and browser copy) in source/pure tests. Do not inspect real AX/clipboard/apps. Draft input must not introduce an accidental own-UI capture/provider path. If guarantee is unclear, resolve source boundary first or defer feature.
- Inspect existing native review layout and SDK plain NSTextView/NSAlert APIs only. Prefer explicit round-menu accessory editing sheet, keeping current review layout/controls unchanged, rather than adding a crowded persistent row. Never instantiate windows/views/panels in task tests.

## Proposed pure model if feasible
- Private [Int:String] keyed by actual immutable card position, not record UUID. Current draft/setter preserve raw Unicode/newlines/whitespace, empty removes. No language comparisons, automatic grades, input normalization or new provider limits.
- An ephemeral immutable roundID UUID can be justified by edit ownership: copies of same round retain it, all constructors/marked/shuffle/restart produce new identity. Do not confuse currentID (source record) with round identity. No Codable/schema/persistence.
- Setter must check captured roundID and current card index, rejecting stale edit after navigation/new round without altering state. Draft edits never reveal, count coverage, mark, or unlock reverse pronunciation. Navigation retains per-position drafts; all derived/fresh rounds and close clear them.
- Prompt/answer/pronunciation remain saved-data projections only. CSV formatter clone via restartedRound has no drafts; actual writer/backup tests must show unique synthetic draft sentinel absent and store/lock bytes unchanged.

## Proposed native effect boundary if feasible
Existing round-operations menu opens explicit plain-text accessory editor. Generic caption/card number only before reveal (do not include hidden word/source/answer). Disable automatic spelling/correction/quote/replacement/completion services where SDK supports them; no microphone/speech/permission/download. Existing draft appears only from in-memory current card. Explicit Keep/Cancel; empty Keep clears that card. No auto save or global key listener.

Owned editor identity invalidated BEFORE endSheet on close/terminate/new-round replacement; confirm rechecks identity/window and pure roundID/index setter. Model guard also handles stale navigation even if native events are delayed. Feedback updates existing summary only, no card/scroll/reveal/speech changes or late show. Actual native editing/focus/text-input-service behavior remains unverified; no claim that OS/third-party input methods are universally offline. Optional feature, no hidden persistence or export of user drafts.

## Meaningful regressions
All modes/directions, multiple cards sharing source UUID with distinct drafts, raw NFD/emoji/newlines/whitespace, repeat edits/clear, navigation/back/gap/boundary retention, stale round/index rejection, reveal/mark/coverage/audio unaffected, fresh/short/marked/shuffled/ordered reset and old copy unchanged, unique draft sentinel excluded from all existing output protocols and notebook bytes. Native wiring only after pure scope and privacy feasibility are sound. Do not force feature or broad editing framework if unsafe.

Batch44 source feasibility passed normal own-process guards without runtime UI/AX testing. Native45 may compose an explicit own-draft section only in reviewView for self-comparison after accepted current-card edit, keeping model.prompt/answer/voice/export saved-only. Prefer a body-only helper with optional no-scroll reset for an accepted edit; export feedback must still update summary only. Draft text is ordinary app input, not encrypted/secure text, and OS input services are outside app-managed no-upload guarantees. Native input should remain explicit/plain, no permanent row/layout growth.

## Native45 scope refinement before wiring
Use explicit NSAlert accessory plain text editor from existing round menu, not a persistent new row. Parent prompt remains saved-only; after an accepted matching edit, an own-draft section may be composed ONLY in existing read-only reviewView for hand comparison. Keep model prompt/answer/speech and all serializers saved-only. A body-only rendering helper can preserve scroll for accepted edit; export callbacks must remain summary-only. Before-reveal dialog caption contains only card number/mode, never saved English/answer. Cancel drops unsaved input; empty Keep removes current draft.

Cancel editor identity BEFORE ending sheet on close/terminate/new round and actual navigation; capture only roundID/index plus editor buffer, confirm through guarded model setter. Clear logical editor state/buffers on finish without promising secure memory erasure. Ordinary text input, no encrypted/secure-field guarantee. Check local Return versus Command-Return behavior from SDK before choosing button equivalents; no global monitors. Disable automatic text checking/substitution/completion where available, but do not claim all OS/third-party input services are offline. No actual native objects in development tests.
