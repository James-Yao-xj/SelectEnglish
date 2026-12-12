# Bug Analysis: local Escape ownership across app windows

## 1. Root Cause Category
- **Category**: E (implicit ownership assumption), B (event observer to controller-effect boundary), D (foreign-window key coverage gap).
- **Specific cause**: ResultPopup's local NSEvent monitor receives app-window events, while the old Escape rule checked only key53 and popup visibility. When another app-owned window receives Escape while the popup is visible, this rule can consume the event and call popup dismissal/controller invalidation instead of leaving it to the intended responder. Adding a draft sheet made this existing shared-handler assumption easier to notice; this is not evidence that the new model sent private input anywhere.
- **Evidence**: Installed NSEvent header documents local monitoring before normal processing; source showed no event-window predicate. The narrowed adapter now supplies event.window===panel to a pure policy. Synthetic metadata regression preserves pending capture/zero dismissal for draft/settings/notebook/unknown-owner Escape, forwards hidden/non-Escape cases, and permits one own-popup dismissal/invalidation. No actual NSEvent/window/keyboard/IME was created or recorded.

## 2. Why Fixes Failed
No failed code fixes. Existing dismissal tests focused on pointer position, pending generation and delayed mouse event cutoffs; they did not test Escape addressed to a sibling app window. The first narrow owner gate passed focused warnings-as-errors checks, full offline suite46 and unsigned universal build46. Undo menu discovery was an assessment, not an attempted Escape fix.

## 3. Prevention Mechanisms
| Priority | Mechanism | Specific action | Status |
|---|---|---|---|
| P0 | Effect ownership | Require visible popup + Escape + actual originating popup window before consuming key | DONE |
| P0 | Consumer regression | Foreign/unknown owner events pass without invalidating pending source work; own Escape follows existing effect once | DONE synthetic tests |
| P1 | Preserve distinct event domains | Keep outside-click point/time rules separate from owner-scoped keyboard handling; keep global keyboard/tap masks unchanged | DONE source review |
| P1 | Callback ownership | Review chooser/editor/request/round/card identity guards before effects; visibility is a separate render/lifecycle fact | DONE source review, native acceptance deferred |
| P1 | Native acceptance | Exercise popup/editor/menu/IME Escape priority on real windows in a later permitted foreground session | NOT EXECUTED |

## 4. Systematic Expansion
- **Similar issues**: Reviewed production local/global monitor registration and popup cancelOperation/onEscape paths. There is one local key monitor; the global monitor remains mouse-only. Normal own-process capture guards prevent self-capture but do not distinguish two windows of the same app. Flow and per-round/card identities independently protect asynchronous save/import/draft callbacks.
- **Design improvement**: The pure decision receives just key code/visibility/target ownership; the one-line native adapter computes actual event window identity. No global listener, generic input framework or change to pointer/generation cancellation semantics was needed. Unknown event origins are forwarded for normal responder handling.
- **Process improvement**: When adding sibling windows/sheets, audit existing app-local observers for receiver scope and test unchanged effect counts for foreign events. A passing single-window test cannot establish this boundary.
- **Confidence**: No numeric priors were recorded, so none are invented retrospectively. Source condition and SDK event scope support the identified gap; pure regressions support the intended predicate/effect boundary. Actual event-window association, responder/IME priority and physical keyboard delivery remain unverified. Do not claim universal race/UX proof.

## 5. Knowledge Capture
- [x] macos/selection-workflows.md owner-scoped Escape contract and test limits updated46.
- [x] guides/cross-layer-thinking-guide.md event/flow ownership review rule updated47.
- [x] Existing task audit/review/native checklist captures evidence; no external issue or messages required.
- [x] No src/templates/markdown/spec tree in this native app repository; no template tree invented.
- [ ] Local final workflow commit at/after authorized deadline. Skill says “Commit the spec updates”; current task explicitly keeps work commits for finalization and forbids questions, so no premature staging/commit or approval request.
