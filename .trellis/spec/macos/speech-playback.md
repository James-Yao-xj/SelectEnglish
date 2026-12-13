# Explicit selected-source speech

## 1. Scope
Main-thread playback of already displayed source, only after a user action. No additional capture, AI/config/key read, preview authorization, automatic speech, audio export, permission request or voice download. Only exact installed Alex; no language/default/personal/third-party fallback. No guarantee about macOS component data handling, physical audio or exact stop scheduling.

## 2. Signatures
- `SpeechEngine.speak(_:rate:requestID:completion:) throws` / `stop()`: main-thread contract, completion on main.
- `SpeechPlayback(makeEngine:)`, `play(_:)`, `stop()`, `canPlay(_:)`, `state/status/onChange`: fake-injectable policy, lazy effects.
- `SpeechRequestRegistry.register(_:requestID:)`, `take(_:)`, `clear()`: checked-Sendable immutable OSAllocatedUnfairLock storage.
- `SystemSpeechEngine`: native adapter, SDK objects confined to main.
- `ResultPopup.updateSpeech(canPlay:isSpeaking:status:isSlow:)`: update/resize only, never present/activate.

## 3. Contracts
Constructor, idle stop and invalid input never create an engine. Blank/over20k UTF16 rejects before new effects via SelectedTextLimit; valid raw Unicode and markup-looking source is unchanged. Play stops prior request, sets token/state before engine call. Stop invalidates token before engine stop; synchronous/late end events cannot revive state. Speech does not count as pending AI/capture work.

Native adapter queries only AVSpeechSynthesisVoiceIdentifierAlex on explicit valid play, constructs its synthesizer only when voice exists, uses a new plain utterance with explicit voice/default rate/prefersAssistiveTechnologySettings=false. No SSML initializer or voice enumeration. Delegate resolves/removes UUID while native utterance is alive BEFORE main dispatch; UUID crosses queues, native objects/pointers do not. Policy and adapter reject stale UUIDs independently. Stop clears registry/active before immediate SDK stop.

AppController stops on currentSource changes and common invalidation (capture, cancel, dismissal, termination). Separate speech status never overwrites AI state. Hidden status consumes no extra popup height; visible status resizes around existing anchor without showing hidden panels.

## 4. Error matrix
| Condition | Result |
|---|---|
| Blank/overbound source | Fixed local guidance; no new engine/request |
| Missing Alex | Fixed install-Alex guidance; no fallback/download |
| Other thrown error | Fixed generic guidance; no source/path/provider error echo |
| Unknown/stopped/replaced end token | Ignore |
| Synchronous completion | Idle, no false speaking state |

## 5. Examples
Good: explicit current-source play with lazy factory and request token; stop before source changes. Base: missing Alex remains retryable. Bad: auto speak on capture, language fallback, late pointer lookup, engine creation during initialization/tests, raw error interpolation.

## 6. Tests and acceptance
`Probe/Tests/Speech/main.swift` injects fake engines only, compiles native adapter without constructing it. Checks zero effects, UTF16 exact/over boundary, raw NFD/markup bytes, replacement/stop/synchronous callbacks, stale tokens, fixed/redacted errors, registry take-once/clear/concurrent take and main observers. Isolated suite/build compile macOS13 arm64+x86_64. Native UI/layout/audio/Alex availability/VoiceOver/hardware/OS13/Intel behavior remains unverified; never run actual synth/voice queries during background development.

## 7. Wrong / Correct
Wrong: dispatch ObjectIdentifier then resolve later; pointer reuse can bind a new request. Correct: atomically take UUID during native callback, dispatch UUID and recheck current request on main.

Wrong: include speech in AI pending-work flag. Correct: stop speech independently, retain existing capture/AI cancellation semantics.

## Recall pronunciation extension — batch15
`NotebookReviewSession.pronunciationText: String?` projects only current sentence source/word/phrase, raw bytes unchanged. Reverse direction returns nil until explicit reveal. No additional context/POS/meaning/usage/example, no history rewriting or eligibility expansion. Derived rounds/navigation reset reverse audio eligibility alongside answer visibility. Blank/over20k historical content remains readable but SpeechPlayback preflight rejects speech.

AppController shares one SpeechPlayback and tracks source/review target; a play action stops prior playback before changing target. Only owning surface shows active/error speech state. Review navigation/new/marked/shuffle/close stops review playback; no event auto starts playback or presents a window. Current-source changes and common cancellation also stop engine as before. Button action rechecks projection, not merely enabled state. No persistence/grades/provider/input changes.

Review projection tests cover every mode/direction, canonical raw-byte content, empty earlier records, reveal/navigation/marked/shuffle relocking and preserved overbound history. Native controls/audio remain unexecuted.

## Normal/slow explicit preference — batch26
SpeechRate normal(default)/slow is main-owned in SpeechPlayback.rate. setRate unchanged no-op; otherwise stop/invalidate current request before updating rate/observer. No engine creation/auto replay/provider/capture/settings or persistence. play(text) unchanged, engine receives snapshot enum. Adapter extension systemValue maps SDKdefault*1 or*0.75, clamped SDKminimum/maximum, not a promise of perceived percent speed. Only plain utterance parameter changes; exact Alex/VoiceOver override policy preserved.

Shared source/footer and review-row checkbox reflects policy, static AX purpose; no extra row. Toggling from either surface stops shared current playback, updates both controls and needs next explicit play. Review mode/round change does not reset this runtime preference; quitting does. Reverse hidden source stays gated, no auto speech. Fake tests default/zero effects/set-noop/active stop/no replay/next selected rate/raw bytes/old-token rejection plus pure numeric SDK constants, no synthesizer/utterance/voice objects or queries. Native speed/audio/layout remains unverified.

### Owner-release regression evidence
Fake-only tests observe weak policy lifetime: release before play creates no engine; active release stops once even with synchronous stop completion, and retained late completion cannot retain/recreate owner or effects. A weak-property test observer avoids requiring newer weak-local syntax. Compile the native adapter but never instantiate synthesizer/utterance/voices/audio in offline checks. This policy lifetime test is not native audible-stop timing proof.

### Refresh eligibility and explicit failures
Button refresh checks whether the UTF16 view reaches the first excess unit before trimming possibly huge imported whitespace. Keep the exact inclusive 20000-unit limit regardless of grapheme boundaries. Explicit play still reports empty before overlong, including overlong blank input, and never truncates accepted source. Test both paths with fake-only speech, including a scalar crossing the boundary. No hard cost guarantee for Foundation bridging or explicit blank classification.
