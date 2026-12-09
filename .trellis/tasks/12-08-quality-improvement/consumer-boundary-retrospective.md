# Bug Analysis: nonempty keys accepted as authorization values

## 1. Root Cause Category
- B, cross-layer contract: settings/client treated a nonempty String as sufficient for its header consumer. Internal CR/LF was not rejected before save/request.
- E, implicit assumption: a trimmed nonempty field was assumed to be a single line.
- D, coverage gap: blank-key tests did not cover embedded line breaks or assert this case's zero-request boundary.

## 2. Why Fixes Failed
No failed production patch was needed in this batch. A new specific local-error test first failed with one mock HTTP attempt; the shared validation fix then passed. The old blank-key guard had a narrower contract, not a complete header-format check. No real service behavior or credentials were inspected, and no retrospective numerical priors are invented.

## 3. Prevention Mechanisms
| Priority | Mechanism | Specific Action | Status |
| --- | --- | --- | --- |
| P0 | One policy owner | AIConfiguration.validateKey shared before nonempty new-key saveBound and client header/HTTP | DONE |
| P0 | Effects evidence | CR/LF/CRLF/U+2028 require a local error and zero fake HTTP | DONE |
| P0 | Privacy evidence | Error must not echo synthetic key material; accepted header bytes stay unchanged | DONE |
| P1 | Layer review | Distinguish independent entry points from duplicate private validation logic | DONE |
| P1 | Compatibility | Blank settings retain old keys; no saved-key migration or automatic rewriting | DONE |

## 4. Systematic Expansion
The same weak-predicate pattern appeared in parsed-port validity, grapheme/UTF-16 bounds, and pre-call/post-call deadlines. Snapshot observation also differs from writer exclusion. Each now has its own narrow consumer-specific contract and meaningful regression. No generic validation framework, broad token parser, blocking coordinator, schema rewrite or historical revalidation follows from this finding. Actual native field interaction and provider semantics remain outside offline evidence.

## 5. Knowledge Capture
- Updated macOS single-line credential contract and shared cross-layer guide. The guide now permits one policy at multiple independently reachable entry points, instead of encouraging removal of required client preflight.
- Full isolated suite, refined Services privacy assertions and universal build/static checks passed in batch55.
- This app repository has no src/templates/markdown/spec tree to synchronize. No command/runtime templates changed.
- Keep spec/code in the final approved work batch: project workflow3.4 and the current user instruction require one final commit confirmation, so no immediate partial spec commit.

## Follow-up: decoded identity is not collection uniqueness
Batch60 exposed another B/E/D boundary: Codable can construct two distinct SavedAnalysis values with one UUID, while the menu and delete filter address rows only by UUID. A real temporary notebook loaded both without error, then one deletion removed both. The missing contract was unique identity across the decoded collection, not a new model-content requirement.

Prevention is the storage-owned uniqueness check before entries/snapshot publication, plus initial-load/reload failure, unchanged original bytes and explicit repair recovery regressions. Do not silently choose one row, regenerate identity, or apply live AI validation to historical content. This preserves the original repairable file and keeps the UI's existing UUID-based contract unambiguous. Full suite/build60 passed; native UI interaction remains unperformed.
