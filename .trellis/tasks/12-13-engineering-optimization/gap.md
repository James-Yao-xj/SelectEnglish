# First unrevealed card lookup

## Change boundary

The review refresh reads firstUnrevealedIndex after user actions. Rescanning the whole revealed prefix after each step takes quadratic work over a complete sequential round. NotebookReviewSession.swift owns one immutable position space and a grow-only set of explicitly revealed positions. Maintain its first missing position as a monotone cursor with a fresh zero for each newly constructed round. Keep the existing set, count, current visibility, navigation, marks, drafts, voice projection and public API unchanged. No controller, persistence, export, schema or UI changes in this part.

Probe/Tests/NotebookReview/main.swift will compare the cached gap with an independent scan of a synthetic reveal history under out-of-order, repeated, copied, hidden and completed states. Existing tests continue to cover all modes, directions and derived rounds. Use identical small synthetic runs before and after, measuring only the model loop including reveal, lookup and navigation. No latency thresholds in tests or claims about native interaction.

## Focused verification

The model now tracks revealedPrefixCount. Only a reveal at the current prefix boundary advances it, walking across any later positions revealed earlier. A lookup takes constant time. Each position enters the prefix at most once per round, so total cursor advancement is bounded by deck size. One reveal can still bridge a long contiguous run. The reveal set still handles noncontiguous positions and unique event counts. Copies advance independently.

The added regression traverses 75 sibling vocabulary cards across 25 records, leaving holes at multiples of 13. It checks the first missing position against a separate Boolean history scanned from zero, then fills each gap, hides and reveals again, and checks the count, jump destination, completion and prior value copy. The first test build identified a duplicate local variable name. After renaming it, a fresh warnings-as-errors compile and the full NotebookReview executable both exited 0. Source/test diff whitespace check passed.

## Bounded local measurement

Temporary harness and binaries under the isolated gap output directory, compiler and runs at nice 10. Swift default optimization, warnings as errors, parse as library, same inputs as the review test except the synthetic entry point. For each N, create N synthetic distinct sentence records and a fresh session outside timing. Repeat three times from a value copy, using DispatchTime uptime nanoseconds. At each position add firstUnrevealedIndex (nil mapped to N) to a checksum, reveal, add the same property again, then advance unless at the end. Assert checksum N², nil gap and count N. The before and after binaries used the same harness.

| Cards | Before median ms | After median ms | Checksum both |
|---:|---:|---:|---:|
| 256 | 5.795 | 0.123 | 65536 |
| 512 | 22.779 | 0.237 | 262144 |
| 1024 | 100.551 | 0.459 | 1048576 |

These samples cover model operations in a sequential traversal. They do not measure native UI latency or guarantee timings across machines. The benchmarks have no pass/fail time threshold.
