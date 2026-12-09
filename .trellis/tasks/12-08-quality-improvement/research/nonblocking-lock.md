# Nonblocking notebook lock experiment

## Question and boundary
The existing observed-byte guard can lose simultaneous cooperating writers. Synchronous NSFileCoordinator can wait on other processes/presenters. Can a nonblocking advisory lock reject contention immediately instead? No production locking was added in this experiment.

## Local evidence
Installed SDK sys/fcntl.h defines LOCK_NB as "don't block when locking". The worker uses flock(LOCK_EX | LOCK_NB) on a stable empty sibling file, not the data file inode replaced by atomic writes. It opens mode0600 with close-on-exec and closes the descriptor after the operation. Do not unlink the lock file after release: removal can split cooperating writers across different inodes.

## Reproduction
Compile nonblocking-lock-worker.swift to a temporary binary. Arguments: temporary directory, label, fresh/stale. Seed notebook with base. A atomically writes then signals entered-A and holds the lock until release-A (maximum5s). B fresh must report BUSY/EWOULDBLOCK while A holds. Release or terminate A, then B stale (base snapshot) must report CONFLICT and C fresh must save. Parent bounds waits and kills leftovers. All paths must be private temporary fixtures.

## Observed
Both normal-close and killed-holder runs passed. Atomic save changed the data inode while sidecar exclusion remained. Contended flock measured about8–10 microseconds locally; this is one syscall sample, not a main-thread latency guarantee or arbitrary filesystem benchmark. Stale retry conflicted, fresh writer succeeded after descriptor/process cleanup.

## Production assessment still required
A small implementation may be viable without lock-acquisition waits, but must hold the stable sidecar lock across disk comparison, encoding, atomic replacement and memory publication. Preserve observed external-change rejection and existing read/write/reload failure guarantees. Report busy as an actionable retry/reload error, never retry automatically. Test actual NotebookStore under externally held lock and after release, not only this worker. Handle create/open/lock failure with no data or memory publication. Document permanent empty sidecar lifecycle, old/uncooperative writers and external deletion/replacement of the sidecar being outside cooperation. LOCK_NB prevents waiting for ownership; normal file operations still have their existing synchronous IO costs. No NSFileCoordinator/main-blocking wait or broad async rewrite is justified by this experiment.

## Batch46 decision
Adopted the small nonblocking sidecar protocol in NotebookStore.persist. Production-held-lock regression failed first, then save/delete preservation, close/retry, stable empty sidecar, open failure/recovery and full existing suite passed. Universal unsigned build passed. The limitations above remain; this does not introduce waiting NSFileCoordinator or a broad async/schema change.
