# One controlled search-publication mutation — batch42

## Scope and safety
Production source/tests unchanged. A task-owned .build/learning-features-search-mutation/ copy of NotebookSearchCoordinator.swift replaced exactly one final-main guard:

`guard let self, self.current === request, request.isValid else { return }`

with `guard let self else { return }`. Worker pre/post evaluation and sort guards, request cancellation and all test code remained unchanged. Compiler used nice10/warnings-as-errors/parse-as-library, existing task module cache, original SelectedTextLimit/Analysis/Storage/NotebookImport/NotebookSearch sources and NotebookSearchAsync/main.swift. No worktree/checkout/app/window/UI/real file reader/network/credentials/audio. Existing test check reports fixed stderr and exit(1), not a fatal/crash path. CFRunLoop fake worker gates have bounded timeouts.

## Observed evidence
Original production coordinator passed full isolated suite40; no coordinator change since then. Mutant compile exit0. Mutant fake-only test process exited1 in about0.39seconds with:

`TEST FAILED: late main-queued result cannot publish after cancellation`

This is expected regression detection, NOT a production failure. It demonstrates assertion sensitivity to losing the combined final-main publication identity+validity boundary after a result is already queued. It does not prove every individual guard is necessary, every race covered, OS/native event delivery or absence of other defects. No additional matrix/production rebuild needed.

Exact one-replacement text comparison verified before removing the temporary mutant source/binary directory. Production source still contains original guard. Build pipeline only compiles Probe/Sources, so mutant was never in the app. Research note is evidence, not an app test dependency or shipped executable.
