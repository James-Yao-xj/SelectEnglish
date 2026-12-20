# Windows client

Windows/App is the Windows-only WPF boundary. Windows/Core and Windows/Tests target portable .NET 10. Keep Probe independent and avoid writing to Mac data paths.

## Selection and transport

Register Ctrl+Alt+T on the HWND. Capture only the original external foreground focused element with explicit non-password status and exactly one UI Automation range. Never copy automatically. Read at most 20,001 UTF-16 units to reject overflow. Expire publication after two seconds. SelectionWorker cancels the wait when superseded. A stuck provider still owns the single worker until it actually exits, even after timeout or cancellation. Never queue another native read while occupied. On failure allow explicit registration retry on the same HWND and hook without capturing, translating or clearing settings. Stop retrying on success. Dispose registration on window close.

SelectionResult carries either exact accepted text or fixed guidance. Never read a range for zero or multiple selections. Check safety again after reading and before classifying content. Keep unsafe controls and provider exceptions indistinguishable, with no password details, exception text or rejected content. A null worker task means busy.

Endpoint edits clear the session key. Edits and cancellation invalidate pending work. Use dispatcher-owned ReadingWork for both UIA and HTTP. Begin the capture before queuing work, without activating the window. Check TryFinish before publishing success or failure. An expired capture cannot activate over a changed foreground target. Preserve ReadingSource.Text for HTTP and favorites even if WPF displays different CR/LF sequences. An edit discards the snapshot. Show the UTF-16 length of the submission candidate, using the raw capture even if displayed line breaks differ. Never truncate a draft. Apply ReadingSource.InputProblem before reading session settings and again in transport. No redirects or logging service bodies. Check 8 MiB inclusive and cancel during reads. Use SourceForm.Normalize to trim and collapse Unicode whitespace before NFC on comparison copies only, followed by token boundary checks in SourceForm.Contains. Reject U+FFFE on new source input before sending because normalization can fail. Preserve historical reads. Do not claim identical Mac token boundaries.

Use ServiceSetup.Check for both explicit local configuration checks and transport preflight. Show fixed guidance for the first failing field without echoing values. Check only format, never probe the service or imply that credentials work. Clear obsolete field and footer feedback on edits. Test provider options using a terminal fake handler and verify the exact source after decoding both JSON layers. Check the original HTTPS authority for empty user or port markers before accepting the parsed Uri. Exercise deferred IdnHost conversion during format checks. Preserve valid international domains, IPv6 and path delimiters. Endpoint and model are trimmed by the UI, keys are not trimmed.

While a translation is pending, reject duplicate manual submissions before changing controls or reading settings. Keep manual takeover of a pending capture and immediate supersession by a fresh global capture. Edits, cancellation and completion release the translation slot. Preserve manual retry results only for identical raw input still represented by the editor. Never reconstruct a saved candidate from the display. Clear on edits or a fresh capture. The labeled offline sample requires an empty idle editor and never calls a provider or creates a candidate.

Use one linked 60-second cancellation deadline across send and body reads. Caller cancellation takes priority when both are observed. Never retry automatically. Count all delivered response bytes before removing a single leading UTF-8 BOM. Parse only occupied memory and dispose the borrowing document before releasing or changing the buffer. Limit vocabulary to eight and expressions to five during provider decoding, before constructing excess items. Do not apply those limits to saved records. Malformed provider content must yield fixed guidance without nested parser errors or raw payload text.

## Storage

Use a fully qualified LocalApplicationData path. Acquire the stable exclusive lock, reread and validate, write a flushed sibling, replace and only then publish. Reject duplicate fields, IDs, unknown fields and stale deletes. Keep Favorite.SameSnapshot aligned with every persisted field, including exact time offset, ordinal text and ordered nested values. Never compare through a lossy encoding. Search persisted content only.

Validate new sources and all analysis fields before saving. Reject blanks, NUL and malformed UTF-16 without retroactively applying new text rules to existing files. Snapshot caller-owned arrays before validation. Create the temporary sibling exclusively and clean up only if creation succeeded and replacement failed. Never sweep other attempts. Test contention with the separate lock holder in Windows/Tests.

A blocked path is not a first-run empty library. Keep stale results labeled after failed reloads and disable deletion and backup until a fresh read succeeds. Backups require a new user-selected JSON path, a fresh validated nonempty disk snapshot of all records, and a non-overwriting final move. Use a short same-directory temporary name independent of the backup leaf. Never export only filtered rows, service settings or the session key. Report completion separately from translation status.

Search the saved text fields independently using OrdinalIgnoreCase with trimmed query only. Keep the input array immutable while filtering. Search owns separate operations from reading. Only current results may publish, retain the selected UUID when present and disable deletion while filtering. Carry only a UUID across consecutive zero-match filters. Consume it on a populated view and discard it for an empty library. Check for cancellation between records and periodically within large historical study lists. After a successful deletion with unchanged query, prefer the next then previous visible UUID from the confirmed view. Resolve against fresh matches, never reuse an old index or stale row. Tab departure or close cancels pending searches. Backup remains whole-library.

Serialize tab and manual reloads off the dispatcher. Superseded reads must not publish errors or results. Disable delete and new backups during refresh. On completion apply the latest query, retaining old records only with a visible failure notice. Invalidate pending reads before writes, tab departure and close. Default deletion to No and identify the row using bounded single-line previews and saved time. Recheck selection after modal confirmation and validate the complete record again against disk even when the preview matches.

Keep list summaries display-only and bound input before scanning text elements. Use both bounded previews and the visible saved time with offset in the list item automation name. Never use a label for identity. Bind full data for search and detail. Keep previous/next within the enabled filtered view and stop at either end. Handle F8 and Shift+F8 only in the focused detail editor. Restrict library keyboard navigation to that tab, prioritize Esc cancellation of active reading work, and never transfer keyboard focus from a background completion.

Admit only one favorite mutation at a time. Run the complete locked transaction off dispatcher. Keep the submitted translation by object identity, clear it only on successful save of that very candidate and retain retries after failure. Prevent ordinary close during writes/backups, keep storage feedback independent from HTTP, and never cancel a committed mutation.

Use LearningText.Format for full analysis displays. Keep optional source or sample prefixes, headings, field whitespace and blank-list placeholders exact. Test formatting separately from serialized records and native layout.

Select sections from structured analysis fields, never via heading searches or editor offsets. Keep independent controls per pane. Preserve the offline example label in every section. During filtering suppress transient deselection and reuse detail only for the exact same favorite instance. A UUID alone does not establish unchanged data after a reload.

## Quality Check

Run from the repository root with .NET 10 SDK.

- `dotnet run --project Windows/Tests -c Release` uses disposable storage and synthetic HTTP.
- `dotnet publish Windows/App -c Release -r win-x64 --self-contained true -o .build/windows/win-x64` must include both public documents.
- After both commands, run `dotnet run --project Windows/Tests -c Release --no-build -- --verify-publish .build/windows/win-x64` from the root. This reads PE headers, framework metadata, declared flat runtime/native assets, Simplified Chinese desktop resources, consistency across present locales and bundled document bytes without launching the app.
- Follow [Windows acceptance](../../../Windows/README.md) on real Windows separately. Never infer runtime behavior from cross-compilation.
