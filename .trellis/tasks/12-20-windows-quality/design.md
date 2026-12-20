# Boundaries
Keep WPF in Windows/App. Put testable state and validation in Windows/Core, deterministic checks in Windows/Tests. Preserve Win32 foreground and password protections, fail closed on stale work. Follow Windows spec for transport limits and atomic data. No Mac code changes. Use a disposable local directory for generated output. Avoid live UIA, automatic input and credential access. Revert each independent behavior by commit if tests contradict it.

## Recovery and export
Distinguish a missing first-run store from a file blocking the data directory. Keep the last readable rows on a failed refresh with a persistent warning, disable delete and backup until a successful refresh. Never label failed initial reads as empty.
Export only after an explicit Save dialog. Read and validate a fresh disk snapshot of all favorites, independent of filters. Serialize v1 data only to an exclusive flushed sibling, move without overwrite and reject empty exports, relative paths, non-JSON names and live file names. No imports, settings or network. A failed export must not invalidate the current list.
