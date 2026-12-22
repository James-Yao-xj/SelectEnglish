# Journal - capyapple (Part 1)

> AI development session journal
> Started: 2026-11-07

---



## Session 1: Native Force Click MVP v0.5
<!-- trellis-session: v=2 fp=68bae43a35ec2ca2 -->

**Date**: 2026-11-07
**Task**: Native Force Click MVP v0.5
**Branch**: `main`

### Summary

Implemented and pushed native macOS selection translation app; actual TextEdit and Chrome Force Click capture passed.

### Main Changes

- Passive CG gesture-to-pressure conversion, off-main AX capture, native AI settings/results/favorites, origin-bound Keychain credentials.

### Git Commits

| Hash | Message |
|------|---------|
| `a5b82c8` | chore: initialize Trellis workflow |
| `e167aef` | feat: add Force Click translation and expression notebook |

### Testing

- [OK] Four gesture checks, mock HTTP success/errors/timeout/cancel, notebook persistence/delete/corruption, independent review/compile, strict signature/plist, CUA live TextEdit50 and Chrome40 capture.

### Status

[OK] **Completed**

### Next Steps

- User enters endpoint/model/key in application; verify real provider before task archive.


## Session 2: Dictionary-style popup v0.6
<!-- trellis-session: v=2 fp=91bb582eaa17b328 -->

**Date**: 2026-11-07
**Task**: Dictionary-style popup v0.6
**Branch**: `main`

### Summary

Replaced large result window with a native dictionary-like popup at the Force Click position.

### Main Changes

- Compact nonactivating panel, native material, bounded multi-screen placement, menu-only startup, local Esc and outside-click dismissal.

### Git Commits

| Hash | Message |
|------|---------|
| `2089093` | feat: show translations in dictionary-style popup |

### Testing

- [OK] Independent compile/review, geometry and regression suites, native visual inspection, Esc/outside-click via inventory, actual authorization/monitor enabled.

### Status

[OK] **Completed**

### Next Steps

- User-configured real AI service validation remains pending; keep active MVP task open.


## Session 3: Vocabulary-first learning popup v0.7
<!-- trellis-session: v=2 fp=76fa4c6630b123e6 -->

**Date**: 2026-11-07
**Task**: Vocabulary-first learning popup v0.7
**Branch**: `main`

### Summary

Completed vocabulary POS/meaning, sentence explanation, then genuine fixed expressions; real DeepSeek public-sample response verified in the compact native popup.

### Main Changes

- Preserved historical favorites and added strict live schema tests; restored explicitly authorized Accessibility and Input Monitoring for the frozen build.

### Git Commits

| Hash | Message |
|------|---------|
| `94376d7` | feat: explain vocabulary before sentence and fixed expressions |

### Testing

- [OK] Independent review, offline service/storage/geometry checks and strict app signature/plist checks passed; real popup response and timeout listener recovery observed.

### Status

[OK] **Completed**

### Next Steps

- Collect user feedback on vocabulary selection and popup readability.


## Session 4: Reduce analysis latency and unblock credential wait
<!-- trellis-session: v=2 fp=0eaa182fed133f56 -->

**Date**: 2026-11-07
**Task**: Reduce analysis latency and unblock credential wait
**Branch**: `main`

### Summary

Explicit non-thinking for official DeepSeek models, concise output, exact last-result memory reuse and asynchronous credential reads; final native acceptance pending protected SecurityAgent handoff.

### Main Changes

- Added total/AI and AX timing, retry bypass, settings invalidation and removal of redundant key-presence decrypt reads.

### Git Commits

| Hash | Message |
|------|---------|
| `4fd53ef` | perf: reduce analysis reasoning and avoid blocking credential reads |

### Testing

- [OK] Offline suite, 10 serialized provider boundary cases, fake-reader background/cancellation regression and independent whole candidate compilation passed.

### Status

[OK] **Completed**

### Next Steps

- User dismisses old Keychain system prompt; install final candidate and measure real public-sample response. Keep task in progress; no measured speedup claimed.


## Session 5: Local API configuration without password prompts
<!-- trellis-session: v=2 fp=9591583b6430cbf5 -->

**Date**: 2026-11-07
**Task**: Local API configuration without password prompts
**Branch**: `main`

### Summary

Replaced Keychain with user-approved per-user local credential file, preserving origin binding and latency fixes; final v0.9 native real-provider request passed without password prompt.

### Main Changes

- File directory0700/file0600, atomic save/delete, no Keychain migration or secret export; local-copy app and v0.9 zip updated.

### Git Commits

| Hash | Message |
|------|---------|
| `51b11f1` | fix: use local API configuration without keychain prompts |

### Testing

- [OK] Temporary fake-key file persistence/permissions/errors, all offline regressions, independent compile/review and strict signing/plist passed. User saved key in native settings; public80-char sample AX0.01s and AI1.9s. Only actual-file metadata read by tools.

### Status

[OK] **Completed**

### Next Steps

- Gather user feedback on everyday popup responsiveness; single-sample timing is not a guarantee.


## Session 6: Install v0.9, clean old copies and publish release
<!-- trellis-session: v=2 fp=8ae6e3437b9a6e25 -->

**Date**: 2026-11-07
**Task**: Install v0.9, clean old copies and publish release
**Branch**: `main`

### Summary

Installed canonical /Applications/SelectEnglish.app, verified running path and native permissions, moved14 obsolete/duplicate app/package artifacts to recoverable Trash, and published private GitHub v0.9 release.

### Main Changes

- Updated install docs; user runtime credentials/favorites untouched. ZIP contains canonical SelectEnglish.app and SHA256 companion.

### Git Commits

| Hash | Message |
|------|---------|
| `3213826` | docs: record installed v0.9 and GitHub release |

### Testing

- [OK] Verified identical signed executable, strict codesign, current-process AX/input allowed+tap enabled, active-location inventory and GitHub asset digest match. No code rebuild or API request.

### Status

[OK] **Completed**

### Next Steps

- Use installed menu-bar app; future updates replace only the application bundle.


## Session 7: Fix full-review findings and install patch0.9.1
<!-- trellis-session: v=2 fp=551c81b6587ac3ed -->

**Date**: 2026-11-07
**Task**: Fix full-review findings and install patch0.9.1
**Branch**: `main`

### Summary

Fixed selected-word vocabulary correspondence, misleading offline instructions and hidden pending-AX click cancellation. Installed/published0.9.1; preserved local credentials/favorites.

### Main Changes

- Shared dismissal state tracks generation and retains initiating-event cutoff through AX completion/AI startup; wrong/empty singleword vocabulary rejected with lexical normalization.

### Git Commits

| Hash | Message |
|------|---------|
| `b603c44` | fix: validate selected words and cancel hidden captures |
| `e4f7b34` | docs: record patch installation and regression validation |

### Testing

- [OK] All offline regressions, new word/dismissal cases, independent candidate compile/review and final codesign/plist passed. Native AX/input access restored after user confirmation; installed app tap enabled. Release asset digest matches; no real API or hardware slow-AX test for patch.

### Status

[OK] **Completed**

### Next Steps

- Collect everyday Force Click feedback; do not rebuild solely for documentation updates.


## Session 8: Kraft-paper popup visual refresh0.9.2
<!-- trellis-session: v=2 fp=827f32884a7a40e2 -->

**Date**: 2026-11-07
**Task**: Kraft-paper popup visual refresh0.9.2
**Branch**: `main`

### Summary

Applied warm kraft-paper background with cached subtle grain/fibers, dark-brown ink and popup-only light appearance; installed and published0.9.2.

### Main Changes

- Preserved rounded panel, geometry, events, cancellation, AI and local storage. Kept config/favorites and removed duplicate local build/packages recoverably.

### Git Commits

| Hash | Message |
|------|---------|
| `c202a3a` | feat: style lookup popup with kraft paper texture |

### Testing

- [OK] Independent bounded review and candidate compile clean, required offline suite/signature/plist passed. Native screenshot inspected; installed app AX/input allowed/tap enabled after existing authorization restoration. Release digest matches.

### Status

[OK] **Completed**

### Next Steps

- Gather user feedback on paper tone and texture strength; no rebuild for docs-only work.


## Session 9: Multi-agent full bug audit on dedicated fix branch
<!-- trellis-session: v=2 fp=ff29d94b694cc449 -->

**Date**: 2026-11-08
**Task**: Multi-agent full bug audit on dedicated fix branch
**Branch**: `fix/full-audit-2026-11-08`

### Summary

Created fix/full-audit-2026-11-08; three full-coverage audits confirmed and repaired P1 stale favorite wrong deletion and P2 queued mouse position mismatch, with final independent check.

### Main Changes

- Production UUID menu selection, immediate selection-preserving refresh, recorded NSEvent screen-point helper, regression tests and audit report. No version, installation, main merge or release change.

### Git Commits

| Hash | Message |
|------|---------|
| `110571b` | fix: preserve favorite identity and recorded click position |

### Testing

- [OK] Five offline groups and unsigned full compile passed independently; production NSMenuItem/temp notebook and synthetic non-posted mouse event regressions. No real credentials/userdata/provider/UI or hardware used.

### Status

[OK] **Completed**

### Next Steps

- Review dedicated branch before any merge or installed application update.


## Session 10: Merge audited fixes and make repository public
<!-- trellis-session: v=2 fp=7179b0c0120a532b -->

**Date**: 2026-11-08
**Task**: Merge audited fixes and make repository public
**Branch**: `main`

### Summary

User explicitly requested merge into main then public repository. Merged dedicated audit branch, pushed main, changed visibility and verified GitHub PUBLIC/default main.

### Main Changes

- Preserved merge history and fix branch; updated current README and visibility guidance. Installed application and all user runtime data remain unchanged.

### Git Commits

| Hash | Message |
|------|---------|
| `2575b52` | Merge full bug audit fixes into main |

### Testing

- [OK] Scanned all279 historical blobs for common credentials/private keys and tracked runtime key/notebook/environment files: zero matches. Verified pushed main merge SHA and public visibility. Source changes are the previously tested audit fixes; no rebuild/re-sign or API calls.

### Status

[OK] **Completed**

### Next Steps

- Repository is publicly accessible; installed0.9.2 remains unchanged until a separate application update.


## Session 11: CET-6 vocabulary selection and v0.9.3 delivery
<!-- trellis-session: v=2 fp=78f39f121f4b8e59 -->

**Date**: 2026-11-08
**Task**: CET-6 vocabulary selection and v0.9.3 delivery
**Branch**: `main`

### Summary

Target CET-6 readers with approximate contextual vocabulary selection; installed and published 0.9.3.

### Main Changes

- Preserve single-word lookup, learning order, existing favorites, runtime credentials and paper popup.

### Git Commits

| Hash | Message |
|------|---------|
| `0f9da7b` | feat: target CET-6 readers in vocabulary selection |

### Testing

- [OK] Independent review, offline regressions, complete signed build, signature check, zero source credential matches, matching remote ZIP digest.
- [OK] Native process: Accessibility authorized; Input Monitoring allowed; global listener active. No live AI quality sample in this task.

### Status

[OK] **Completed**

### Next Steps

- Evaluate vocabulary choices during ordinary use; exact official list matching requires a future lexicon-backed policy.


## Session 12: Prepare public beta distribution and onboarding
<!-- trellis-session: v=2 fp=be7d23a6bdf813a2 -->

**Date**: 2026-11-08
**Task**: Prepare public beta distribution and onboarding
**Branch**: `main`

### Summary

Published verified universal0.10.0-beta.1, native first-use guidance, MIT/privacy/install/security docs, dual-host CI and bounded real CET6 sample evidence.

### Main Changes

- Formal Developer ID+notarytool path fails closed; explicit ad-hoc beta path and public prerelease with matching remote checksum.

### Git Commits

| Hash | Message |
|------|---------|
| `5a37379` | feat: prepare universal public beta distribution and onboarding |
| `184d20c` | docs: record beta validation and failed-release artifact handling |
| `4434e8a` | docs: record passing dual-architecture CI and external release gates |

### Testing

- [OK] Six offline groups and independent review passed; arm64/x86_64 macOS15 GitHub hosts both passed Universal13 build checks in run42450081428.
- [OK] Isolated native first-launch help visually checked. Four public real AI samples recorded. No actual runtime key read. Working installed0.9.3 unchanged; QA copy in Trash.

### Status

[OK] **Completed**

### Next Steps

- User has no Apple Developer account; formal identity/notarization and clean other-Mac/min13/Intel Force Touch QA remain external prerequisites before general stable distribution.


## Session 13: Rewrite reader-facing README
<!-- trellis-session: v=2 fp=1abd67ffab8c51ae -->

**Date**: 2026-11-09
**Task**: Rewrite reader-facing README
**Branch**: `main`

### Summary

Replaced operational-report style README with Chinese product overview, real features, clearly illustrative learning sample, quickstart and focused docs links.

### Main Changes

- Retained accurate beta/unnotarized, approximate CET6, automatic text transmission, plaintext key and compatibility boundaries.

### Git Commits

| Hash | Message |
|------|---------|
| `3aea968684379b3c26297cb84f2444ff99899d55` | docs: present SelectEnglish through its reading workflow |

### Testing

- [OK] Independent docs review, valid local links and clean whitespace; no runtime changes or rebuild.

### Status

[OK] **Completed**


## Session 14: SelectEnglish eight-hour quality improvement
<!-- trellis-session: v=2 fp=7b3e48abc656f593 -->

**Date**: 2026-12-09
**Task**: SelectEnglish eight-hour quality improvement
**Branch**: `main`

### Summary

Completed approved background quality fixes, offline verification, local work commits and task archive.

### Main Changes

- Source/Unicode/input and transport correctness; notebook conflict/reload/identity protection; native usability and failure guidance.

### Git Commits

| Hash | Message |
|------|---------|
| `bdc79cc9c6f0153ff306f8810b132c923e175e3e` | fix: improve learning correctness and local reliability |
| `4dfdfcc9837a2de44072bebba504b88c700b7575` | docs: record quality improvement evidence |

### Testing

- [OK] Final complete isolated offline suite plus universal unsigned build/static bundle/fingerprint checks passed.

### Status

[OK] **Completed**

### Next Steps

- Separate native/provider acceptance before any publication; no automatic continuation or push.


## Session 15: Local notebook learning workflows
<!-- trellis-session: v=2 fp=659b8ef6a2350f95 -->

**Date**: 2026-12-12
**Task**: Local notebook learning workflows
**Branch**: `main`

### Summary

Completed the authorized background-only improvement window and local learning features. Final offline verification passed; native UI/audio/model/hardware acceptance remains deferred. Local work only, no push or publication.

### Main Changes

- Add cancellable ordered favorites search and fixed bidirectional sentence/word/expression recall, short rounds, marks, reveal coverage, private drafts and same-card hide.
- Add protected TXT/JSON/CSV and exact-deck export, bounded additive frozen-preview import, installed-Alex-only explicit normal/slow speech and popup event ownership safeguards.
- Capture executable contracts, consumer-boundary retrospectives, rejected research and precise offline/native evidence limits; archive only this never-PR-backed main task.

### Git Commits

| Hash | Message |
|------|---------|
| `eef503dbbdabbd795a738e901d23e2ed9486164a` | feat: add local notebook learning workflows |
| `cbb6abe1284f0eccd2b829023e001e4546be5db9` | docs: record learning feature evidence |

### Testing

- [OK] Final complete task-isolated offline suite passed, including fake owner-release speech assertions; no user data or live provider/audio.
- [OK] Unsigned arm64+x86_64 build51 remained current; final static four-file/resources/system-dependency/minOS checks and expected three input changes passed, no rebuild.
- [OK] Context9/10 bounds, helper syntax/archived repository discovery and three rewritten manifest references passed. Two original historical JSON terminal blank lines retained as documented formatting exceptions.

### Status

[OK] **Completed**

### Next Steps

- Separate permitted foreground acceptance for layout, keyboard/IME/VoiceOver, installed/missing Alex and audible stop; real model, OS13 and Intel hardware remain unverified.


## Session 16: SelectEnglish engineering performance and reliability
<!-- trellis-session: v=2 fp=68fb78190e3efcab -->

**Date**: 2026-12-13
**Task**: SelectEnglish engineering performance and reliability
**Branch**: `main`

### Summary

Reduced startup work, notebook reload, search and export costs. Added cooperative cancellation, bounded response handling, clipboard safeguards and isolated test binaries. Passed 21 offline programs, unsigned universal build and strict typechecks on both targets. Native and live service verification remain outstanding.

### Git Commits

| Hash | Message |
|------|---------|
| `b0f3f2c` | perf: reduce startup, analysis and notebook costs and isolate offline tests |
| `e34719b` | docs: record engineering optimization measurements and verification |

### Status

[OK] **Completed**


## Session 17: Windows x64 desktop preview
<!-- trellis-session: v=2 fp=738ede023147e2a2 -->

**Date**: 2026-12-20
**Task**: Windows x64 desktop preview
**Branch**: `feat/windows-client`

### Summary

Native WPF client with UIA selection, HTTPS analysis and local favorites, independent Astra review. Portable tests and cross-publish passed. Windows runtime checks pending.

### Git Commits

| Hash | Message |
|------|---------|
| `6cef9dfa04b69353b98589263f09405c0e60ee65` | docs: plan a separate native Windows client with Trellis |
| `ffc57dee634f75db7a7d39544e2cbf8e3e70ccf7` | build: isolate Windows desktop, portable core and test projects |
| `f0ba0322f23a5b4442227f00151171c71ec9cd90` | feat: persist Windows favorites with guarded writes and stale delete checks |
| `233b8be65db3e4f05d78b12c5e6e9b9c1621da65` | feat(windows): capture one focused external selection with a bounded UIA worker |
| `a22a2340301c649ac45b656b7358c692eb02c53f` | feat(windows): bound and validate one-shot HTTPS analysis |
| `ad49c9fa607a630e304ff320b63858b74a30871f` | test(windows): exercise transport boundaries with synthetic responses |
| `4e1610090596487af648393bd665420c94cbc479` | test: include intercepted HTTP checks in the Windows portable suite |
| `7a7f0727868c9c6483b716908b0ac4b251769b7a` | feat: connect Windows reading, session settings and searchable favorites |
| `4686f475ee21070f0457aad186a53f5a545b9439` | ci: validate Windows publish output and bundle platform-specific guidance |
| `77be64400e661c41decde7fe3bb71ca2d3271a31` | fix: reject ambiguous favorite fields and prevent relative storage fallback |
| `77b979b88f075382a039b52f7883c182bed28b10` | fix: search stored content only and bound multiline list previews |
| `e04bb384c571a4378ffa2f39fbf7a80bacbe6f6c` | docs: capture Windows engineering contracts and Astra review findings |

### Status

[OK] **Completed**


## Session 18: Windows seven-hour quality iteration and x64 preview
<!-- trellis-session: v=2 fp=c08a0d71f17600da -->

**Date**: 2026-12-21
**Task**: Windows seven-hour quality iteration and x64 preview
**Branch**: `feat/windows-client`

### Summary

Windows-only work 5d3f954..abff7a4 on feat/windows-client. Hardened capture, transport, saved data, navigation, keyboard and packaging. Local unsigned SelectEnglish-windows-x64-1c0b837.zip. No push, app launch or live API.

### Main Changes

- Archive 2026-12/12-20-windows-quality includes handoff, progress and SHA-256.

### Git Commits

| Hash | Message |
|------|---------|
| `dbd96e2` | docs: plan seven-hour Windows quality iteration and verification |
| `718472a` | fix(windows): preserve pending translations on shortcuts without an external target |
| `83e2dea` | perf(windows): preserve common Han text in nested analysis requests |
| `b2269b5` | feat(windows): add cancellable favorite reads with shared snapshot validation |
| `5b02a6e` | refactor(windows): pair each search hint with its validated learning section |
| `49695e8` | perf(windows): build bounded favorite labels in a fixed character span |
| `413c632` | fix(windows): align translation help with available controls |
| `46b8287` | test(windows): reject ambiguous runtime and dependency manifests |
| `324c077` | docs(windows): cover cancellation priority and locked-library recovery on desktop |
| `1c0b837` | docs(trellis): record independent Windows archive verification rehearsal |
| `abff7a4` | docs(trellis): record final Windows preview checksum and offline results |

### Testing

- [OK] Offline Release passed with two Windows-only skips. Eight package tests, x64 publish validation, 402 ZIP members, independent checksum and CRC passed.

### Status

[OK] **Completed**

### Next Steps

- Run Windows-native acceptance including no-delete sharing, competing backup publication, UI Automation, WPF and Narrator.


## Session 19: Mac per-application copy fallback
<!-- trellis-session: v=2 fp=0be85eb2193e0c7c -->

**Date**: 2026-12-21
**Task**: Mac per-application copy fallback
**Branch**: `feat/windows-client`

### Summary

Approved apps can use targeted copy after failed AX selection. Kept browser consent separate and updated disclosure. All 22 offline tests and unsigned universal build passed. No live desktop or install.

### Git Commits

| Hash | Message |
|------|---------|
| `90627ae` | fix(mac): allow opt-in copy fallback for apps with unreadable selections |
| `18d2b0f` | docs(mac): explain per-app copy consent and verification |

### Status

[OK] **Completed**


## Session 20: Mac reassessment fixes and build 22 verification
<!-- trellis-session: v=2 fp=6f14f6fa35610456 -->

**Date**: 2026-12-22
**Task**: Mac reassessment fixes and build 22 verification
**Branch**: `feat/windows-client`

### Summary

Integrated apostrophe matching, filtered vocabulary, exact save and confirmed deletion, silent empty selections, long-text preview and thinking preferences. Passed 22 offline executables, stress replay and universal beta package. No live UI or API test.

### Git Commits

| Hash | Message |
|------|---------|
| `7815eef` | Merge remote-tracking branch 'origin/main' into feat/windows-client |
| `00873e5` | Keep source-matched vocabulary in mixed macOS sentence responses |
| `d8922bc` | Keep sentence analysis when the sole vocabulary item omits possessive ’s |
| `ae04e1b` | Distinguish Mac build 22 from the public beta and check Swift 5.9 before compiling |
| `740e2f4` | fix(mac): make favorite writes idempotent and validate deletion snapshots |
| `af2eb02` | fix(mac): guard popup actions, preview long selections and confirm favorite deletion |
| `e5c2808` | feat(mac): support explicit thinking modes in compatible AI requests |
| `b1e0e9c` | refactor(mac): isolate AI settings and persist thinking preferences |
| `8d56ca7` | docs(mac): distinguish build 22 selection, privacy and AI behavior |
| `735f572` | build: omit agent workspaces from source archives while retaining checkout history |
| `a234ba9` | docs(trellis): capture Mac review decisions and regression contracts |
| `cd27c3e` | test(mac): record review verification and replayable vocabulary and save stress tests |

### Status

[OK] **Completed**
