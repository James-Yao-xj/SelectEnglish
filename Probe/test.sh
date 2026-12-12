#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
probe_tests="$PWD/.build/tests"
mkdir -p "$probe_tests/module-cache"
swiftc -module-cache-path "$probe_tests/module-cache" Probe/Sources/GestureGate.swift Probe/Tests/main.swift -o "$probe_tests/gesture-tests"
"$probe_tests/gesture-tests"
swiftc -parse-as-library -module-cache-path "$probe_tests/module-cache" Probe/Sources/SelectedTextLimit.swift Probe/Sources/Analysis.swift Probe/Sources/Storage.swift Probe/Sources/NotebookImport.swift Probe/Sources/NotebookMenuSelection.swift Probe/Tests/Services/main.swift -o "$probe_tests/service-tests"
"$probe_tests/service-tests"
swiftc -parse-as-library -module-cache-path "$probe_tests/module-cache" Probe/Sources/SelectedTextLimit.swift Probe/Sources/Analysis.swift Probe/Sources/Storage.swift Probe/Sources/NotebookImport.swift Probe/Tests/NotebookConcurrency/main.swift -o "$probe_tests/notebook-concurrency-tests"
"$probe_tests/notebook-concurrency-tests"

swiftc -parse-as-library -module-cache-path "$probe_tests/module-cache" Probe/Sources/SelectedTextLimit.swift Probe/Sources/Analysis.swift Probe/Sources/Storage.swift Probe/Sources/NotebookImport.swift Probe/Sources/NotebookMenuSelection.swift Probe/Sources/NotebookSearch.swift Probe/Tests/NotebookSearch/main.swift -o "$probe_tests/notebook-search-tests"
"$probe_tests/notebook-search-tests"

swiftc -parse-as-library -module-cache-path "$probe_tests/module-cache" Probe/Sources/SelectedTextLimit.swift Probe/Sources/Analysis.swift Probe/Sources/Storage.swift Probe/Sources/NotebookImport.swift Probe/Sources/NotebookSearch.swift Probe/Sources/NotebookSearchCoordinator.swift Probe/Tests/NotebookSearchAsync/main.swift -o "$probe_tests/notebook-search-async-tests"
"$probe_tests/notebook-search-async-tests"

swiftc -parse-as-library -module-cache-path "$probe_tests/module-cache" Probe/Sources/SelectedTextLimit.swift Probe/Sources/Analysis.swift Probe/Sources/Storage.swift Probe/Sources/NotebookImport.swift Probe/Sources/NotebookReviewSession.swift Probe/Tests/NotebookReview/main.swift -o "$probe_tests/notebook-review-tests"
"$probe_tests/notebook-review-tests"

swiftc -parse-as-library -module-cache-path "$probe_tests/module-cache" Probe/Sources/SelectedTextLimit.swift Probe/Sources/Analysis.swift Probe/Sources/Storage.swift Probe/Sources/NotebookImport.swift Probe/Sources/NotebookExport.swift Probe/Sources/NotebookReviewSession.swift Probe/Sources/NotebookCardExport.swift Probe/Tests/NotebookExport/main.swift -o "$probe_tests/notebook-export-tests"
"$probe_tests/notebook-export-tests"

swiftc -parse-as-library -module-cache-path "$probe_tests/module-cache" Probe/Sources/SelectedTextLimit.swift Probe/Sources/Analysis.swift Probe/Sources/Storage.swift Probe/Sources/NotebookExport.swift Probe/Sources/NotebookReviewSession.swift Probe/Sources/NotebookCardExport.swift Probe/Sources/NotebookImport.swift Probe/Tests/NotebookImport/main.swift -o "$probe_tests/notebook-import-tests"
"$probe_tests/notebook-import-tests"

swiftc -parse-as-library -module-cache-path "$probe_tests/module-cache" Probe/Sources/SelectedTextLimit.swift Probe/Sources/Analysis.swift Probe/Sources/Storage.swift Probe/Sources/NotebookImport.swift Probe/Sources/NotebookImportCoordinator.swift Probe/Tests/NotebookImportAsync/main.swift -o "$probe_tests/notebook-import-async-tests"
"$probe_tests/notebook-import-async-tests"

swiftc -parse-as-library -module-cache-path "$probe_tests/module-cache" Probe/Sources/SelectedTextLimit.swift Probe/Sources/Analysis.swift Probe/Sources/Storage.swift Probe/Sources/NotebookImport.swift Probe/Sources/NotebookReviewSession.swift Probe/Sources/NotebookCardExport.swift Probe/Sources/NotebookExport.swift Probe/Tests/NotebookCardExport/main.swift -o "$probe_tests/notebook-card-export-tests"
"$probe_tests/notebook-card-export-tests"

swiftc -parse-as-library -module-cache-path "$probe_tests/module-cache" Probe/Sources/SelectedTextLimit.swift Probe/Sources/SpeechPlayback.swift Probe/Sources/SystemSpeechEngine.swift Probe/Tests/Speech/main.swift -o "$probe_tests/speech-tests"
"$probe_tests/speech-tests"

swiftc -module-cache-path "$probe_tests/module-cache" Probe/Sources/PopupGeometry.swift Probe/Tests/Geometry/main.swift -o "$probe_tests/geometry-tests"
"$probe_tests/geometry-tests"

swiftc -module-cache-path "$probe_tests/module-cache" Probe/Sources/PopupDismissalState.swift Probe/Tests/Dismissal/main.swift -o "$probe_tests/dismissal-tests"
"$probe_tests/dismissal-tests"

swiftc -module-cache-path "$probe_tests/module-cache" Probe/Sources/PopupMouseEvent.swift Probe/Sources/PopupDismissalState.swift Probe/Tests/MouseEvent/main.swift -framework AppKit -o "$probe_tests/mouse-event-tests"
"$probe_tests/mouse-event-tests"

swiftc -module-cache-path "$probe_tests/module-cache" Probe/Sources/OnboardingPolicy.swift Probe/Tests/Onboarding/main.swift -o "$probe_tests/onboarding-tests"
"$probe_tests/onboarding-tests"

swiftc -module-cache-path "$probe_tests/module-cache" Probe/Sources/SelectedTextLimit.swift Probe/Sources/SelectionExtraction.swift Probe/Tests/Selection/main.swift -o "$probe_tests/selection-tests"
"$probe_tests/selection-tests"

swiftc -module-cache-path "$probe_tests/module-cache" Probe/Sources/SelectedTextLimit.swift Probe/Sources/Analysis.swift Probe/Sources/BrowserCopyFallback.swift Probe/Sources/SelectionCapturePermit.swift Probe/Sources/SelectionCommand.swift Probe/Tests/BrowserCopy/main.swift -framework AppKit -framework ApplicationServices -o "$probe_tests/browser-copy-tests"
"$probe_tests/browser-copy-tests"

swiftc -parse-as-library -module-cache-path "$probe_tests/module-cache" Probe/Sources/SelectedTextLimit.swift Probe/Sources/ClipboardSelectionTransaction.swift Probe/Tests/Clipboard/main.swift -framework AppKit -o "$probe_tests/clipboard-tests"
"$probe_tests/clipboard-tests"

swiftc -module-cache-path "$probe_tests/module-cache" Probe/Sources/SelectionCapturePermit.swift Probe/Sources/SelectionCommand.swift Probe/Tests/SelectionCommand/main.swift -framework AppKit -framework ApplicationServices -framework Carbon -o "$probe_tests/selection-command-tests"
"$probe_tests/selection-command-tests"

swiftc -module-cache-path "$probe_tests/module-cache" Probe/Sources/DeferredCaptureTriggerState.swift Probe/Sources/PopupDismissalState.swift Probe/Tests/DeferredTrigger/main.swift -o "$probe_tests/deferred-trigger-tests"
"$probe_tests/deferred-trigger-tests"

swiftc -module-cache-path "$probe_tests/module-cache" Probe/Sources/SelectedTextLimit.swift Probe/Sources/SelectionCapturePermit.swift Probe/Sources/SelectionExtraction.swift Probe/Tests/CaptureCancellation/main.swift -o "$probe_tests/capture-cancellation-tests"
"$probe_tests/capture-cancellation-tests"
