# Bug Analysis: ellipsis mistaken for a technical-name prefix

## 1. Root Cause Category
- E, implicit assumption: any period immediately before a candidate was treated as part of a technical token.
- D, coverage gap: examples protected .NET but omitted ordinary ASCII ellipses before CET-6 vocabulary and expressions.

## 2. Why Fixes Failed
The earlier overlap fix corrected search progress, and the later optimization correctly preserved that search behavior. Neither changed the boundary predicate. Differential testing used a reference sharing that predicate, so both implementations agreed on the same linguistic error. This was a scope limit of that evidence, not a failed optimization proof.

## 3. Prevention Mechanisms
| Priority | Mechanism | Action | Status |
| --- | --- | --- | --- |
| P0 | Semantic examples | Pair ellipsis prose/expression acceptance with .NET and System.NET rejection cases | DONE |
| P0 | Contract | Specify exactly-three-dot boundary and fourth-dot leading-name preservation | DONE |
| P1 | Review | Treat differential equivalence and language validity as distinct evidence | DONE |

## 4. Systematic Expansion
The matcher is shared by vocabulary and expressions, so both require examples. Keep single-query dotted classification separate. No broad regex/tokenizer rewrite is warranted by this defect.

## 5. Knowledge Capture
- Updated macOS selection-workflows.md, the applicable domain spec.
- Added Services regressions; first run failed on valid prose, then complete suite passed after the predicate change.
- Generic template sync does not apply: this application repository has no src/templates/markdown/spec tree.
- Spec/code commit remains in the final work batch. Project workflow Phase3.4 explicitly requires a presented batch plan and user confirmation before git commit; do not create a partial spec-only commit mid-task to bypass it.
