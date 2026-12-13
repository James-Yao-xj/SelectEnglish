# Short-circuit saved-field search

## Boundary before editing
In Probe/Sources/NotebookSearch.swift the predicate stops at the first hit, but every query first copies every saved field into an array per record. Traverse original fields directly and stop at the same hit. Keep Swift NFC and case-insensitive literal matching, query trimming, blank behavior, cancellation checkpoints, raw record identity and order. No alternate folding, validation, caching, UI, coordinator, storage or sort changes.

Probe/Tests/NotebookSearch/main.swift needs isolated second-word and second-expression matches because the original fixture also has those strings in its source. Check cross-field misses and single inclusion on repeated matches. Run focused search and coordinator regressions. Measure first-field, final-field and missing terms on the same synthetic records using a temporary renamed original and the candidate in one process with default compiler settings. Compare returned IDs and order. All temporary sources, binaries and caches live under .build/engineering-optimization-tests/search.

## Local measurements and results
Compared a temporary copy of the original implementation (only enum renamed) with the new production method in the same default-optimization Swift executable. The synthetic set had 2,000 distinct UUIDs, each with an English source beginning with Early and eight repeated sentences containing decomposed café, a translation and explanation, eight vocabulary items and five expressions. The last example ended in example-4. Timed the two-argument synchronous filter only with DispatchTime. Each variant warmed up once per term, followed by six measurements per term alternating execution order. The checks outside the timer required every UUID in original order for both hit cases and zero results for the miss.

| Query location | Original median ms | Short circuit median ms |
| --- | ---: | ---: |
| First field (early) | 14.09 | 6.65 |
| Last example (example-4) | 165.30 | 154.87 |
| No match (absent) | 163.68 | 151.28 |

Local synthetic results only. They exclude UI rendering, scheduling and storage. First-field hits can skip the nested collections entirely. Last-field hits and misses still search every field and avoid building the temporary array.

Focused NotebookSearch and NotebookSearchAsync executables compiled with warnings as errors and exited 0 at nice 10. New checks isolate every second vocabulary and expression field, reject matches across siblings, and check single inclusion when two fields match. Existing raw-byte, UUID, chronology, temporary store, cancellation and latest-publication checks passed. The synchronous test includes synthetic menu items. No actual input or windows were used. Scoped Git whitespace check passed.
