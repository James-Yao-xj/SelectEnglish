# Boundaries
Keep WPF in Windows/App. Put testable state and validation in Windows/Core, deterministic checks in Windows/Tests. Preserve Win32 foreground and password protections, fail closed on stale work. Follow Windows spec for transport limits and atomic data. No Mac code changes. Use a disposable local directory for generated output. Avoid live UIA, automatic input and credential access. Revert each independent behavior by commit if tests contradict it.

## Recovery and export
Distinguish a missing first-run store from a file blocking the data directory. Keep the last readable rows on a failed refresh with a persistent warning, disable delete and backup until a successful refresh. Never label failed initial reads as empty.
Export only after an explicit Save dialog. Read and validate a fresh disk snapshot of all favorites, independent of filters. Serialize v1 data only to an exclusive flushed sibling, move without overwrite and reject empty exports, relative paths, non-JSON names and live file names. No imports, settings or network. A failed export must not invalidate the current list.

## Search
A 30k synthetic nested library allocated ~4.8 MB per last-field match pass, before list binding. Remove per-row closures and skip empty-query copies. Preserve OrdinalIgnoreCase, every persisted text field, original order and strict UUID selection. Measure long fields separately before deciding on background handling. Display the actual saved offset, never append a misleading UTC label.

A Chinese miss over 10k synthetic 4k-character sources took ~48 ms before binding. Use separate latest-operation ownership for searches. Delay only typed nonempty queries by 90 ms, then scan captured immutable rows off dispatcher. Reuse all rows for empty query, retain selected UUID if still present, disable selection/deletion during pending work, cancel on tab departure and close. Keep backup independent.

## Background reload
Synthetic 10k nested v1 reads took ~88 ms median on the dispatcher path. Run tab/reload reads on a worker, serialize just these reads to bound overlapping decodes, supersede waiting requests and publish only the active result on the dispatcher. Stale failures are silent. Never hold a worker slot during publication. Synchronous reads already in progress may finish. Cancel search on reload, use the latest query after loading. Disable deletion and starting backup until refresh completes. Tab exit, close and writes invalidate pending loads. Keep atomic writes and already-started backups independent.

## List navigation
Bind source and translation labels via a one-way converter, leaving the v1 record contract and full detail untouched. Inspect at most 1,024 UTF-16 units, drop the final potentially incomplete text element at a cut, collapse whitespace on the preview and truncate at complete text elements. Add local Ctrl+F and an explicit way from results into detail. Do not override ongoing operation cancellation, trigger translation, delete or steal focus on asynchronous completion.

## Background mutations
10k temporary nested v1 records took ~98 ms to add and ~84 ms to remove. Run one explicit add/delete at a time off dispatcher, retaining the existing disk lock and atomic update. Reject repeated attempts while pending, never cancel an admitted write. Invalidate reload/search, pause new reloads/backup and use current query on completion. Track the exact candidate instance so an old save cannot consume a new translation, including identical text. Keep write feedback separate. Defer normal close during local write/backup without blocking the dispatcher, allow retry after errors. No guarantee during forced termination.

## Service setup
The return button bypasses validation and malformed model names can be serialized with replacements. Share one pure format check between the explicit settings action and transport preflight. Preserve source-first rejection, current HTTPS path and key rules and ordinary model names. Reject embedded controls, malformed Unicode, literal whitespace or backslashes in URLs. Feedback names only the first offending field, never includes submitted values or implies connectivity. No automatic request, key storage or change to direct selection analysis.

## Reading retries and sample
An explicit manual retry may keep the prior display and its existing save eligibility only for the exact same raw original still represented by the editor. Only a successful current response replaces it. Clear on edit, mismatch or fresh capture, including CR/LF-equivalent new captures. Never reconstruct a saved candidate. Supply a labeled local example only in an empty, idle editor, without reading settings, sending requests or creating a save candidate. Keep live translation explicit.

## Response decoding
Exercise fixed parse guidance and absent inner errors on malformed provider structures and encodings. Preserve the stream parser's UTF-8 BOM handling, duplicate rejection, validation of every alternative and first-choice semantics. Measure the extra managed copy when parsing an already buffered 8 MiB body. Consider parsing the occupied memory directly only if measurable. No live HTTP.

## Learning text
The existing joins create a formatted string per vocabulary and expression row, then copy the result again for details. A disposable benchmark shows reduced allocations for populated lists with a single builder. Use one portable formatter for live, sample and saved presentations. Preserve all whitespace including the exact prefix and separators. Do not alter stored data, introduce truncation or infer WPF layout speed from string timings.

## Section navigation
The existing result is one text block and a filter rebind may clear the selection before restoring the same row. Render individual sections directly from structured fields, never by finding heading strings. Default to all for each new result, retain the sample label in every mode, and show the full source in the all-sections detail. Keep save, search and backup on complete data. Skip intermediate selection events during rebind and preserve the exact same row instance without rebuilding its detail. Reset caret and scroll on new content only, never take keyboard focus.

## Portable publish checks
Windows CI already runs the Release suite and self-contained publish, then checks just four filenames. Replace that check with an explicit test executable mode, using .NET metadata readers only. Validate GUI x64 PE headers, required libraries and declared native/runtime files, self-contained framework metadata and exact public document copies. Detect stale docs before refreshing the local output, exercise broken disposable copies, and keep CI read-only with no artifact upload or launch.

## Preview inventory
The current .deps.json omits all 156 localized files. In portable verification require the Chinese desktop resource baseline and consistent resource sets across shipped locales. For the local final package, use the explicit SDK PublishOutputs manifest for the chosen publish root. Exclude PDBs, reject mismatched trees and symlinks, round-trip names and member contents, and produce a SHA-256 sidecar without replacing existing outputs. No release automation. Use synthetic ZIP fixtures before the deadline.

## File sharing
Exercise replacement with an open snapshot reader and recovery when replacement is denied. Permit Windows access-denied and I/O failures only at the blocked path and replace boundaries. Assert original bytes, reader contents, no orphan and successful retry. Add an explicitly Windows-only no-delete-share check for hosted tests, report a skip elsewhere. Use temporary Unicode directories throughout.

## Capture wait lifetime
The existing wait does not observe operation cancellation until the provider returns or two seconds elapse. Separate the single worker gate from the native adapter. Cancellation and timeout end the wait without releasing the worker until the actual synchronous read exits. A fresh shortcut still supersedes old work, never reuse old text, queue another worker or lower target/password checks. Only fake gated delegates in tests.

## Selection diagnostics
Keep same-process, explicit non-password and focused-element guards. Classify only after safety checks. Give separate fixed guidance for missing text support, empty/multiple ranges, excessive length and unusable text. Never route rejected strings into the editor, disclose sensitive control status or include exception details. Recheck current operation, time and foreground before publication. Test with pure data and fake workers only.

## Endpoint authority
Local .NET accepts empty user information and silently removes an empty port before sending. Check the original HTTPS authority before using the parsed target. Reject these two mistakes before transport, retain IPv6, explicit ports, international names, path @ and ordinary Uri path normalization. No DNS or real requests.

## Shortcut recovery
Startup currently tries once, forcing a restart and loss of session settings after a shortcut conflict. Allow explicit registration retry on the same dispatcher, HWND and hook only while unavailable. Own at most one successful registration until close. Keep messages in the header separate from analysis and storage. No polling, read, request or focus transfer to another tab during retry.

## In-flight manual submission
Translate currently cancels any active HTTP request before resending, even if an unchanged submission came from a second click. Gate translations on the dispatcher before changing presentation or reading settings. A new capture still supersedes HTTP and manual translation may replace a pending capture. Edits, cancellation and completed requests allow another submit. No key comparisons, time-based debounce, suppression after completion or billing guarantee.

## Provider array limits
A 3.63 MB synthetic envelope with 30,000 vocabulary rows allocated 22.42 MB on the calling thread before rejection. Stop at the first excess item using provider-only options. Preserve 8/5 inclusive limits, per-item duplicate rejection, null/missing checks and existing favorites compatibility. Measure typical calls as well as rejected responses.

The 64 KiB read scratch array dominates a 309-byte fixture. Compare 8 KiB per request without pooling sensitive bytes. Verify a raw UTF-8 scalar crossing reads, exact 8 MiB, overflow, unknown length and cancellation. Accept more reads at the upper limit only if bounded local results are reasonable.

## Damaged history
Exercise real v1 deserialization through the portable loader with one valid row followed by a malformed one. Cover absent and null constructor fields, null array items, unmatched surrogate escapes and invalid UTF-8. Require a failed refresh rather than a partial snapshot. Verify no mutation or backup, then repair and reuse the same loader. Keep historical blank optional study details readable.

## Superseded nested searches
One synthetic v1 row of 100k vocabulary or expression items with a repeated 256-character Chinese field kept scanning for 39–46 ms after requesting cancellation at 1 ms. Check the existing request token periodically in both item loops. Keep literal per-field matching, no input truncation or additional queued work. No guaranteed deadline inside a single string comparison.

## Backup destination names
The temporary sibling appends 37 characters to a user-chosen leaf. Verify a 245-character ASCII JSON filename using temporary storage. If the sibling cannot be created, use a short independent per-attempt name in the same directory. Keep exclusive creation, durable flush, no replacement, and collision cleanup boundaries.

## Accessible saved rows
The ListBoxItem name currently includes only the source preview. Use bounded single-line source and translation previews plus the same saved minute and UTC offset as the visible row. Share date formatting, keep UUID selection, search and serialization independent. Labels need not be unique when all three displayed values coincide. No extra record fields in automation names.

## Confirm the selected favorite
The delete dialog currently identifies no record. Display a fixed question and undo warning with bounded source, translation and saved time on separate lines. Collapse control characters and explicit bidirectional formatting controls in label copies without stripping combining marks or emoji joiners. Keep the default No, owner and post-dialog identity check. Same-label changes must still fail the locked full-record comparison.

## Position after deletion
Successful delete loses the selected UUID and currently reselects the first match. Remember only the next and previous visible IDs from the confirmed row's displayed array, scoped to this write and query. Select from the freshly filtered snapshot by ID, next then previous then first. No fallback hint for failed writes, changed query, saves or reloads. A superseding search owns publication. Never invoke an action or move keyboard focus from this hint.

## Continuous detail reading
Today a reader must leave the detail, move in the list and reenter. Provide previous/next buttons alongside the existing search count, and local Shift+F8/F8 only inside the detail editor. Navigate within the current filtered order, verify selected object identity, stop at both ends and suspend while the list is disabled. Keep selection changes on the ordinary detail path. No focus call on asynchronous refresh, no global binding or change to scrolling keys.

## Simulated deadlines
Existing waits test caller cancellation only. Inject just the scheduling of the linked request deadline through the existing internal handler constructor. Keep production CancelAfter at 60 seconds. Trigger expiry after the fake handler or body reaches a known stall. Observe timeout guidance, stream disposal, caller precedence and independent subsequent success without real timers for the behavior under test.

## Deferred URI validation
Local synthetic endpoints with a leading combining mark or fullwidth slash in the host passed format checks but Uri.IdnHost threw during request construction. Access the same host representation during offline setup to return fixed field guidance on conversion failure. Do not resolve DNS, change valid international names or claim general hostname verification.

## Request shape and settings feedback
Exercise the provider option with a terminal in-memory handler. Compare the exact selected string after both JSON layers and ensure user content cannot add a message. Lock current host/model behavior without asserting provider acceptance. Source review also finds that changing settings hides field errors but leaves an earlier format success in the footer. Update stale feedback without extra key reads, service checks or changes to active cancellation.

## Source length
The reading header has no indicator before submit. Use one UTF-16 limit for UIA, HTTP and the counter. Format the current submission candidate's raw string length, including CR/LF and surrogate pairs. Refresh on initialization, edits and after assigning a captured source even if the displayed text did not change. No per-edit normalization or text scanning, MaxLength, truncation or submission side effects.

Source review found that manual submission of blank or oversized drafts reads the session password before the transport rejects the text. Reuse the same fixed preflight before any WPF settings access. Retain transport checks for direct callers and exact display mismatch rejection for captures.

## Comparison-form allocation
Regex replacement recreates even ordinary single spaces. Compare optional StringBuilder and an exact-length two-pass approach on synthetic data. The latter uses fewer bytes for repeated runs. Keep original Trim, Unicode whitespace and NFC order, compare with the prior expression and check preservation through intercepted HTTP. No new source or response limits.

A BMP differential run exposed U+FFFE: UTF-8 validation accepts it, but .NET normalization rejects it after sending. A failing intercepted request confirmed the gap. Reject just that unsupported noncharacter in new reading sources, not in saved records or general text fields.

## Overlapping source hits
A rejected 10k-character hit in 20k repeated letters triggered a full comparison at every following position (~43 ms in Release). Skip only starts whose preceding atom already proves InsideLeft. Resume at punctuation and whitespace to preserve overlapping matches and dotted names. Keep the existing case comparison, right boundary and UTF-16 indexing. Cover later hits, supplementary letters and repeated terms against the original loop.

## Single-word provider validation
A padded 300,006-character synthetic vocabulary field cost ~299 µs for two normalizations versus ~141 µs when reused. Reuse the comparison copy during the source check. Observe cancellation between decoded rows, continue validating after finding the isolated word, and defer missing-word guidance until malformed fields have been rejected. No cancellation guarantee inside synchronous framework calls.

## Recover position after a search miss
An empty result unsets Entries.SelectedItem, so clearing a typo loses the selected UUID. Keep just the prior UUID through consecutive empty filtered views. Consume it on the next populated view, clear it when the whole snapshot is empty and resolve only to a current match. Leave cancellation, delete neighbors and transient deselection unchanged. Make clearing the query available to mouse users alongside the existing keyboard path.

## Exact stale-delete comparison
A synthetic one-row deletion with 10k words and 10k phrases allocated ~10.35 MB on the calling thread, including two complete serializations of the selected row. Compare decoded fields in the locked transaction instead. Check every nested value and order, exact saved time with offset, ordinal source and analysis strings. Reject malformed selection objects, preserve readable legacy records and test unchanged disk bytes for all stale cases. Separately measure reserving ID capacity on the already decoded array.

## Shortcut without an external foreground target
Capture currently calls Begin before checking the HWND, thread and process, cancelling even a pending HTTP request on a shortcut in our own window. Test this ordering with a stalled fake request. Decide admission synchronously before touching controls or UIA. Keep HTTP and its status on an invalid target. Still discard any older capture on target loss so a rapid switch back cannot publish stale text. Give idle guidance without activation. Valid external targets still supersede work before attempting the provider.

## Raw vs displayed line endings
An LF capture rendered with CRLF creates a 40,024-byte temporary string at the 20k limit, twice on a same-source retry. Compare corresponding line spans without normalizing the full string. Skip CRLF as one break, preserve trailing breaks, NUL rejection and ordinal comparison for all other UTF-16 units. Keep the exact-match shortcut. Compare against Replace and measure dense mixed-line overhead. Share one display decision for retry without letting display equivalence authorize reuse across distinct raw inputs.

## Study section counts
Both panes currently require opening each study list to discover that it is empty. Show the actual array lengths, including zero, on their existing section links. Use the same short Chinese label with units for accessibility. Update before revealing a new answer and keep the links selectable. Avoid scanning formatted fields, changing the body headings, adding decorations or capping older saved lists.

The read-only editor currently has the same automation name in every section. Include its selected section label and offline identity when applicable, reset on clear. Never copy provider fields or selected text into that name. Verify the real pane logic against disposable in-memory control substitutes, separately from native acceptance.

## Why a favorite matched
The visible source and translation can both omit the matched field. Track the first matching section in the existing ordinal scan, preserving source, translation, explanation, vocabulary, expression order. Keep one compact code per match only for the latest published filter. Check the visible array, index and row instance before showing a fixed hint in SearchStatus. Never display the query or change sections, focus, identity, disk format or backup scope. Benchmark 30k rows with 8 words and 5 expressions before and after.

## Search completion and dispatcher ownership
A portable queue with distinct synchronization contexts for successive callbacks reproduced a stale bind. After TryFinish, the outer await had not resumed. Clearing synchronously bound two rows and the delayed continuation then rebound one. Apply rows with a synchronous callback at the same ownership check as match hints, as for reload. Keep empty searches synchronous, cancellation silent and UI state changes inside the callback. This models a possible schedule without claiming native reproduction.

## Occupied backup destination
An existing destination costs a full disk read, serialization and durable temporary write before failure (~122 ms, ~27.7 MB thread allocations for 5k rows). Reject visibly occupied names after path validation and before reading history. Distinguish this case for retry guidance. Keep the non-overwriting move as the final authority, including when existence cannot be determined. Test independent source damage and a destination occupied after preflight via SaveSnapshot.

Simultaneous publication is a Windows acceptance check. A local .NET macOS race sometimes produced two successful moves to the same path, reproduced without application code. The product is Windows-only. Keep the deterministic occupied-target test portable, require a single complete winner on Windows CI, and avoid adding a non-shipping native adapter or treating a process-local lock as cross-process protection.

## Service response guidance
An HTTP 413 currently suggests checking the model, and 404, 408 and 503 give the same generic message. Map only known status groups to short fixed actions. Separate service timeouts from the local deadline and oversize requests from the response cap. Do not infer a particular account balance or outage, display provider headers, consume an error body or retry. Use the intercepted handler with a never-ending stream to assert guidance, disposal, cancellation precedence and recovery.

## Analysis error display boundary
The WPF catch previously trusted every InvalidOperationException, including framework errors. Restrict display to the private sealed ServiceError from fixed client messages. Keep existing exception base type and exact guidance, including timeout, preflight and malformed responses. Test synthetic unexpected errors directly at the presentation boundary and retain the existing retry suffix in WPF. No observed live data leak claimed.

## Transport faults
Distinguish DNS, TLS, proxy tunnel and premature response end only from typed .NET categories. Keep unknown errors generic and never inspect exception text. Inject failures before headers and after partial reads, including cancellation races. Verify fixed UI messages, original caller token, closed streams, one send per attempt and explicit recovery on the same client.

## Explicit keyboard route to settings
Only the settings page currently offers focus on the first invalid field. Handle Ctrl+comma before tab-specific shortcuts, once per press. Select settings synchronously, reuse the same local format check as the return button, focus the first invalid field or the endpoint on success. Keep valid checks in settings unless the return button was chosen. Do not edit fields, submit, activate another window or redirect on passive errors. Reference XML lists live settings without sufficient runtime behavior evidence, so avoid adding competing UIA announcements.

## Search input work before debounce
FindAsync.Trim runs before any await, even for a request immediately superseded. Synthetic Release median over 15 after 5 warmups measured 5.16 ms with two million U+3000 characters on either side of a word and 4,000,640 caller bytes for two million x characters surrounded by spaces. FirstMatch does no extra trimming. Keep the immediate empty-library and short blank paths. Delay unbounded trimming until after debounce on the existing worker. Represent a worker-detected blank with no filtered result so the original snapshot returns without section hints. Preserve one guarded callback. This does not bound WPF editor costs.

## Request text encoding
A terminal fake measured 141,073 HTTP body bytes for 20k common Han characters. The model also sees a long sequence of escape codes in the inner JSON. A disposable trial allowing only Basic Latin and CJK Unified Ideographs via the standard JavaScriptEncoder produced 61,073 bytes while preserving decoded text. Limit the change to request serialization on both layers. Leave HTML-sensitive characters, bidi controls and other non-ASCII ranges escaped. Check exact round trips including nested structural text, model options and the input limit. No changes to response parsing, source validation or disk formats. The spelling of the JSON seen by a model can change, and model output and costs are unmeasured.

## Fenced payload allocations
A 1.5M-character synthetic translation with outer whitespace and CRLF fences allocated 16.20 MB through the terminal fake, versus 10.20 MB bare. Trim and slice the first string as ReadOnlySpan<char>, compare the entire closing line ordinally, then deserialize from that span. Keep existing line rules, empty-choice rejection, validation of later choices, size and cancellation guards.

## Favorite identifier allocation
Temporary full v1 reads show 30k valid rows allocate 22.89 MB with gradual set growth and 21.77 MB with known capacity. Reserving immediately also doubles the 30k-null case. Validate all rows first, then reserve once and reject repeated IDs. The second pass may use more work for early duplicates among otherwise valid rows. Keep field validation, order, error type, callbacks and mutation guards unchanged. Exercise corruption through reload, add, remove and backup.

## Removing one validated favorite
The locked update already rejects duplicate IDs. Find the selected ID once in the freshly validated disk order, verify the exact row snapshot, and copy the prefix and suffix into one array. Never use the old visible index. Temporary full 30k deletion allocated 22.54 MB using FindAll versus 22.02 MB using span spreads, with similar durable write time. Check boundaries and reordered on-disk neighbors with identical display fields.

## Cooperative favorite refresh
On disposable 30k snapshots a 2 ms cancellation timer cannot stop the existing synchronous decode (~60 ms total). DeserializeAsync on an asynchronous file stream stopped in ~2.6 ms, at a normal full-read cost of ~57 vs 50 ms. A derived FileStream polling synchronous reads also costs ~4 ms and cannot interrupt pending asynchronous IO. Use supported async reads only for refresh, keep opening off dispatcher inside the existing serialized slot, share missing-path policy, format and row checks. Pass cancellation through the parser and check between validated rows. Never cancel admitted mutations or backups. Hold the slot through disposal, even for uncooperative readers. Exercise controlled stream cancellation, stale failure, recovery and real temporary v1 data. No hard cancellation deadline.

## Replacement during asynchronous decoding
The sharing fixture only copies a synchronous handle. Interleave a real store mutation between two positive asynchronous reads on a temporary v1 file larger than the parser buffer. Invoke the mutation at the read boundary in a test-only stream without a sleeping writer or a production hook. Require the complete old rows through that handle, the complete new rows on fresh read and no left-over sibling. On a Windows sharing refusal require unchanged bytes and retry only after closing. Keep the separate denied-replacement case. The existing Windows workflow runs the portable executable, including these checks.

## Implicit record formatting
SelectionResult already avoids embedding selection text in implicit string output. Check the raw reading, analysis, learning items, favorite and pending save records for the same behavior. No explicit production logging or display dependency on their ToString was found. WPF has a template and an accessible name converter but no list text path. Specify the existing Source property for native prefix lookup without changing the enabled state. Keep explicit search, previews, formatting, equality and stored fields unchanged. This does not protect against explicit property access or diagnostic tools that enumerate fields.

## Original-only favorite detail
The list preview is bounded and All is the only detail containing the source. Give the favorites pane an Original section next to Translation so a reader can read the complete source independently. Return the stored string directly, without a prefix, trimming, normalization, answer fields or heading detection. Leave the live reading and offline example controls alone. Use the existing wrapping selector with one more two-character label, keeping the initial All selection and same-instance reuse. A narrow window may wrap to an additional line. Verify field isolation, Unicode, legacy sizes, display-only scope and native acceptance instructions.

## Search location in the section picker
The status hint and the control it refers to are separated. Pair the fixed label with its typed LearningSection at the existing ownership check. Mark just that selector with a triangle inside its existing six-unit padding, using the current foreground so checked and keyboard focus styles remain distinct. Supply a fixed automation status. Clear it on invalidation and before new work. Refresh the marker before the same-instance detail shortcut without changing the checked radio, scroll, focus, raw text or filter order. No new command, query scan or horizontal space.

## Satellite identity validation
A disposable copy of the current publish still passed after substituting the German PresentationFramework satellite for Simplified Chinese and after substituting five bytes of junk. Metadata inspection found matching assembly names and cultures plus at least one manifest resource for all 156 original satellites. Use PEReader on each unlinked satellite without loading the assembly. Exercise valid, misplaced, empty-manifest and malformed cases with portable synthetic metadata. This verifies structure and declared identity only, not resource content, integrity or provenance.
