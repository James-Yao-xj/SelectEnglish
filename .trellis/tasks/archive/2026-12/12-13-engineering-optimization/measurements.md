# Replaying local measurements

Use macOS with the Swift command line tools. From this task directory, run one case at a time. The script locates the project from its ancestors, including after archive.

```sh
bash measure.sh comparison
bash measure.sh sort-cancel
bash measure.sh base
```

The script uses synthetic records, compiles one program at a time with whole-module -Onone and warnings as errors, then uses /usr/bin/time -l. Both steps run at nice 10. Temporary binaries and temporary source copies are removed on ordinary exit. The module cache stays under the isolated engineering test directory. The store and reload cases create disposable directories in the system temporary directory.

| Case | What to inspect |
| --- | --- |
| comparison | Dictionary of Unicode test inputs combined three ways. Requires byte equality with split/join followed by NFC. The helper changes visibility only in a temporary source copy. |
| fence | Original and current fenced JSON extraction agree on bytes or rejection. |
| sort-cancel | Size, mixed-date flag and three median milliseconds for pre-batch-24 ordering, current ordering and injected cancellation. Ordered input cancels at its first check. Mixed input cancels after key creation. |
| base | Frozen-model checks with shared storage, independently decoded bytes and an edited final record. |
| store, reload, import | Synthetic initial loads, repeated unchanged versus changed disk snapshots, or duplicate versus empty planning. |
| text, csv, coverage | UTF-8 output counts or hashes, including a large sequential deck for coverage. |
| display, deck, review | Large formatted history, deck construction, or copy versus in-place draft edits and availability checks. |

Current sources are used unless a local reference implementation is explicitly included. Earlier before/after samples in progress.md are historical observations. The harness does not reconstruct intermediate revisions or guarantee timings. Process peak RSS includes setup, compiler RSS is separate, and near-zero timings are below useful resolution. See progress.md for fixture sizes and tradeoffs.

## Experiments outside the 13 replay cases

The seven other benchmark files are research snapshots. `eligibility-bench.swift` uses top-level Swift statements. `choices-bench.swift` compares two local decoders and requires both a variant (`old` or `new`) and a count (1 or 30000). Running it without arguments will trap. Neither file exercises the production client. The lookup, menu, nested, order and speech experiments need selected app sources. Compiling them against later revisions can change which implementation is measured.

The exploratory response-probe.swift intentionally leaves a synthetic request unfinished and may exit via watchdog. It is excluded from replay and the regression suite. Do not compile task Swift files together. Each experiment has its own entry point. For the actual regression suite use `python3 verify.py test`, then `python3 verify.py build` for an isolated unsigned app. Do not launch the app for these checks.

## Test runner isolation

From this directory run `python3 test-isolation.py baseline`, then `python3 test-isolation.py`. Both use a fake compiler in a disposable project. The first command reconstructs the shared output and launch paths in a temporary copy of the current runner and expects suite A to run suite B's first program. The second uses the unchanged runner, checks the identities in both suites and verifies error propagation and cleanup. Neither command compiles Swift or reconstructs an entire historical checkout.
