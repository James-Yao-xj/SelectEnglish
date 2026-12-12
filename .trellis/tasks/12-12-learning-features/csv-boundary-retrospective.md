## Bug Analysis: Unicode-adjacent CSV quote escaping

### 1. Root Cause Category
- **Category**: E (implicit assumption), B (consumer-format boundary), D (coverage gap).
- **Specific cause**: Foundation's default text replacement did not escape ASCII U+0022 followed by some combining/variation scalars. CSV requires that structural ASCII quote be doubled regardless of Unicode grapheme neighbors. General text-search behavior was assumed to be delimiter behavior.
- **Evidence before fix**:8 synthetic cases compared with independent Python string replacement and CSV parsing: default option mismatched4 (acute-after/variation-after/quotes-and-accent/grave-CRLF); literal option mismatched0. Actual production NotebookCardExport generated header/data row widths[2,3] for U+0022 U+0301 before a comma, instead of[2,2]. Probes use synthetic data only and exit normally, no deliberate CLI crash.

### 2. Why Fixes Failed (if applicable)
No failed code fixes. Initial ordinary-quote/multiline/NFD tests passed but did not place combining marks immediately beside the CSV delimiter. An independent parser alone cannot cover input cases not supplied to it. The first narrow fix adds options.literal to quote replacement; no search/provenance matching change.

### 3. Prevention Mechanisms
| Priority | Mechanism | Specific action | Status |
|---|---|---|---|
| P0 | Exact protocol escaping | Literal ASCII quote replacement in NotebookCardExport only | DONE |
| P0 | Consumer regression | Adjacent acute/variation selector/ZWJ/grave/repeated quote packets in source/word/meaning/translation; independent Python csv restores exact bytes/two fields | DONE focused |
| P1 | Scope boundary | Keep natural-language canonical matching distinct from CSV syntax | DONE source/spec review |
| P1 | Knowledge capture | Update macOS notebook spec and shared consumer-boundary guide | DONE |
| P1 | Full integration | Offline suite + unsigned universal build | DONE suite28/build28; audit.md |

### 4. Systematic Expansion
- **Similar issues**: Searched production replacingOccurrences uses. Only CSV is manual protocol encoding. Menu title newline replacement is presentation; leave it. JSON uses JSONEncoder/JSONSerialization; do not replace those with manual escapes.
- **Design improvement**: No broad abstraction or byte encoder needed; the proven literal option fixes this owner while preserving Unicode payload and existing output budget/atomic writer.
- **Process improvement**: Protocol tests must vary Unicode neighbors of ASCII separators, not merely put accented words elsewhere. Independent consumers and raw UTF8 comparisons remain useful together.
- **Confidence**: No numerical priors were recorded before investigation, so none are invented retrospectively. Changing only the match option discriminated the hypothesis, and the actual encoder's pre-fix third column plus post-fix independent-parser regression support high confidence for these cases, not a universal proof over all Unicode.

### 5. Knowledge Capture
- [x] .trellis/spec/macos/notebook-learning.md protocol-literal contract/regression.
- [x] .trellis/spec/guides/cross-layer-thinking-guide.md delimiter versus natural-language boundary.
- [x] Existing learning-features PRD/audit captures narrow local fix; no separate issue/service needed.
- [x] No src/templates/markdown/spec tree in this native app repository; no invented template tree to sync.
- [ ] Commit with final local workflow at/after authorized deadline. trellis-break-loop says “Commit the spec updates”; current user instruction explicitly defers work commits to finalization and forbids questions, so no premature spec commit/staging or approval question.
