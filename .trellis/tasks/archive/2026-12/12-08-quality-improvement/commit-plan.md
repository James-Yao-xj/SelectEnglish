# Final proposed work-commit plan

User confirmed this plan with “行”. All paths below are recognized task changes; execute the approved local sequence. No push/publication/app launch. Current branch remains main.

## 1. fix: improve learning correctness and local reliability

Keep backend validation/persistence and native presentation together: the new recovery error directs users to the new reload button, and controller guards consume shared backend policies. Include tests, compiler inputs, public guidance and specs in this product commit.

- Probe/Sources/Analysis.swift
- Probe/Sources/ClipboardSelectionTransaction.swift
- Probe/Sources/SelectionExtraction.swift
- Probe/Sources/SelectionReader.swift
- Probe/Sources/Storage.swift
- Probe/Sources/SelectedTextLimit.swift
- Probe/Tests/Services/main.swift
- Probe/Tests/Clipboard/main.swift
- Probe/Tests/Selection/main.swift
- Probe/Tests/NotebookConcurrency/main.swift
- Probe/test.sh
- PRIVACY.md
- docs/evaluation/README.md
- docs/evaluation/cet6-cases.json
- Probe/Sources/PopupMouseEvent.swift
- Probe/Sources/ResultPopup.swift
- Probe/Sources/main.swift
- Probe/Tests/MouseEvent/main.swift
- docs/INSTALL.md
- .trellis/spec/macos/index.md
- .trellis/spec/macos/selection-workflows.md

- .trellis/spec/guides/cross-layer-thinking-guide.md

## 2. docs: record quality improvement evidence

Task plans, final review, journal draft, audit, retrospectives, offline research and task-only helpers; not bundled runtime code.

- .trellis/tasks/12-08-quality-improvement/audit.md
- .trellis/tasks/12-08-quality-improvement/boundary-retrospective.md
- .trellis/tasks/12-08-quality-improvement/build-isolated.py
- .trellis/tasks/12-08-quality-improvement/check.jsonl
- .trellis/tasks/12-08-quality-improvement/commit-plan.md
- .trellis/tasks/12-08-quality-improvement/consumer-boundary-retrospective.md
- .trellis/tasks/12-08-quality-improvement/design.md
- .trellis/tasks/12-08-quality-improvement/implement.jsonl
- .trellis/tasks/12-08-quality-improvement/implement.md
- .trellis/tasks/12-08-quality-improvement/journal-draft.md
- .trellis/tasks/12-08-quality-improvement/prd.md
- .trellis/tasks/12-08-quality-improvement/research/file-coordination-worker.swift
- .trellis/tasks/12-08-quality-improvement/research/file-coordination.md
- .trellis/tasks/12-08-quality-improvement/research/nonblocking-lock-worker.swift
- .trellis/tasks/12-08-quality-improvement/research/nonblocking-lock.md
- .trellis/tasks/12-08-quality-improvement/review.md
- .trellis/tasks/12-08-quality-improvement/task.json
- .trellis/tasks/12-08-quality-improvement/test-isolated.py

## Unrecognized dirty files

None observed. Build/test outputs are ignored and excluded.

## Approved follow-up sequence

After one confirmation, make the two work commits above on the existing main branch, without amend/push. Then archive only quality-improvement with task.py archive --skip-branch-validation: this task never had a PR/feature branch, matching the option documented by the archive validator. Do not falsify branch metadata or change the current branch. Archive generates its own managed commit; add_session.py then records journal-draft.md content with the two real work hashes and generates the journal commit. Other active tasks are excluded. Approval received; archive/journal follow the two work commits.
