# Progress

## 1 · Provider validation
Baseline 5d3f954, plan dbd96e2. Reproduced ambiguous duplicate translation acceptance, then 9f01983 rejects duplicate fields in both envelope and payload while accepting unknown metadata. Reproduced off accepted from coffee, then 04a5308 added UTF-16-aware token boundary checks with 19 table cases and intercepted request regression. Release portable suite passed. No app rebuild yet. Next: isolated word requirement in AnalysisClient.Decode currently regex misses quoted words and some technical terms. Compare Mac Analysis.swift, add differential tests including punctuation, digits, Unicode, and avoid changing raw text. Then streaming cancellation/invalid-response safety, and follow implement.md. This task supersedes no other active Trellis task.
