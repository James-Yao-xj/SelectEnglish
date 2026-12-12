# Bounded review initialization — batch40 baseline

Default compiler settings match app build (no -O), nice10, synthetic sources432UTF8bytes/20words/5expressions, three sequential samples per case. No UI or provider effects.1000records JSON2431001bytes;5000records JSON12155001bytes, below import50MiB.

5000 vocabulary: all first67.43–68.08ms/middle71.38–72.00/end76.03–76.45; ten first66.60–67.03/middle71.96–72.65/end77.68–77.92. Expressions ten20.79–23.98ms.1000 vocabulary ten13.72–15.92ms. Full console probe checksum2025180. These are bounded local core timings, not UI latency/provider performance/statistical evidence or efficacy. No physical behavior was tested.

Source flatMaps all eligible cards before taking10/20. Small optimization justified: bounded construction should stop after the requested quota from the same first-eligible selected record/fallback. Full deck semantics stay on original path. No cache/cap/async redesign. Post-change measurement pending.

## After bounded projection
Same compiler/nice10/fixture/three-sample harness; checksum remains2025180.5000 vocabulary ten first0.01ms/middle0.24/end0.47–0.49, expressions ten0.01–0.46. Full vocabulary still68.05–80.24ms and expressions20.56–23.63 (unchanged algorithm, timing variation expected).1000 vocabulary ten0.01–0.11ms. No native UI timing or universal speed guarantee; selected-ID scan/eligibility can still require traversing entries/unusable historical fields. No further stress sampling needed absent a new gap.
