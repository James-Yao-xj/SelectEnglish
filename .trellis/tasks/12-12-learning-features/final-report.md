# Learning feature improvement report

Authorized window:2026-12-12T03:13:37Z–11:13:37Z. Finalization begins after the window; no more scheduling or feature development. Base5889206, local main, unpublished.

## Delivered
- Local favorites search with latest-request cancellation, UUID-safe actions and stable saved/newest/oldest display order.
- Fixed sentence/vocabulary/expression rounds in both directions;10/20/all cards, independent marks/subsets, shuffle/ordered restart, actual reveal counts/gap navigation and same-card hide.
- Optional raw per-card self-comparison drafts, in-memory only, guarded against late round/card edits; no grading or persistence.
- Explicit TXT/native JSON/Q&A CSV exports plus exact-current-deck CSV. Protected atomic destinations, literal Unicode-safe CSV protocol quotes and shared50MiB JSON/import boundary.
- Bounded protected regular-file JSON import with frozen preview, byte-aware duplicate/conflict checks, additive atomic commit, cancel/stale guards and existing nonblocking notebook lock.
- Explicit installed-Alex-only source/card pronunciation, normal/slow runtime option, shared ownership and reverse-answer gate. Scoped Command-F/Command-W and popup Escape ownership fix.

## Verification
Final complete task-isolated offline suite passed, including fake speech owner-release checks. Unsigned universal build51 remains current: no source/resources changed after it. Static final4file/resource/no-symlink/system-dependency/minOS checks passed; source changes since50 are exactly expected3inputs, none newer than binary. Context9/10 paths and limits and helper syntax passed. Source/spec/current-evidence whitespace checks passed; original historical artifact-provenance-43.json and artifact-provenance-50.json each retain their terminal blank line under the no-overwrite evidence rule. No unnecessary rebuild.

Source manifest SHA256: f9123884c58be22efedf31349652beb440dd5c89b07f0f5411fa27e10559935f
Executable SHA256: 1478850f934125a4052bf32224037043b67266635e368020a045bb2b405cfe15

## Limits
No foreground UI, real AX/clipboard/credentials/user notebooks, voice lookup/synthesis/audio, live model/API, push or release. Tests use fake services/temp files and unposted synthetic native menu/event metadata; this is not native acceptance. UI/layout/focus/IME/VoiceOver/audio/Alex availability/real-model quality/OS13/Intel hardware remain unverified. Reveal counts/marks are not mastery or spacing. Drafts are ordinary memory, not encrypted/secure-erasure input. System/input-method policies remain outside app-managed guarantees. Stable-sidecar locking protects cooperating new writers only; sync IO/path races/power-loss and process-quit completion remain outside guarantees. Wait for export success before quitting.

Detailed evidence, rejected experiments and deferred NOT EXECUTED native checklist are in review.md/audit.md. Other active tasks are untouched. Work commits precede archive/journal; local history/journal hold final commit references.

Implementation work commit: `eef503dbbdabbd795a738e901d23e2ed9486164a`.
