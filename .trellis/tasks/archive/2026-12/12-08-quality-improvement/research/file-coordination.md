# Notebook coordination experiment

## Question
Can a coordinated comparison plus atomic replacement prevent two stale cooperating processes from both reporting successful saves?

## Evidence source
Installed macOS SDK Foundation/NSFileCoordinator.h, read on 2026-12-08. Ordinary content updates use empty writing options, even when implemented by temporary-file rename. `forReplacing` means replacing an item with a different item and can ask presenters to accommodate deletion; it is not the ordinary atomic-save option. Coordinated writers wait for other coordinated readers/writers and presenters.

## Reproduction
Worker source is `file-coordination-worker.swift`; compile it as the single source file with swiftc to a temporary binary. It accepts temporary directory, label A/B, mode plain/coordinated. Seed directory/notebook with `base`. Start A and wait for entered-A; start B and wait for ready-B. In plain mode, wait for B completion then create release-A. In coordinated mode, verify B cannot enter while A holds the accessor, then create release-A and collect both results. Every worker wait is bounded at five seconds; the parent must terminate leftover workers on failures. Never use a real notebook path.

## Observed results
- plain: A=SAVED, B=SAVED, final=A. A overwrote B despite both having checked the original bytes.
- coordinated: A=SAVED, B=CONFLICT, final=A. B's stale snapshot was rejected after A committed.

## Decision
No production change in this batch. Wrapping the current main-thread store method in synchronous coordination would add a wait on another process or presenter. A production extension should first design off-main ownership, completion/failure publication and cancellation behavior; preserve existing history/schema and observed external-change protection. Coordination would cover cooperating writers only, not arbitrary uncoordinated external programs, crash durability or storage failures.

## Later alternative
Batch46 adopted a distinct nonblocking advisory sidecar protocol after the experiment in nonblocking-lock.md. The rejected synchronous NSFileCoordinator wrapper and its waiting/presenter concerns remain unchanged.
