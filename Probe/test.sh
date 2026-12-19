#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
probe_tests="$PWD/.build/tests"
mkdir -p "$probe_tests/module-cache"
# Concurrent suites share the compiler cache, never the executables they run.
suite_dir="$(mktemp -d "$probe_tests/run.XXXXXX")"
trap 'rm -rf "$suite_dir"' EXIT

# Compile each independent executable in one frontend pass. Keep debug checks on.
run_test() {
    local name="$1"
    shift
    swiftc -whole-module-optimization -Onone -module-cache-path "$probe_tests/module-cache" \
        "$@" -o "$suite_dir/$name"
    "$suite_dir/$name"
}

notebook=(Probe/Sources/{SelectedTextLimit,Analysis,Storage,NotebookImport}.swift)

run_test gesture-tests Probe/Sources/GestureGate.swift Probe/Tests/main.swift
run_test service-tests -parse-as-library "${notebook[@]}" Probe/Sources/NotebookMenuSelection.swift Probe/Tests/Services/main.swift
run_test notebook-concurrency-tests -parse-as-library "${notebook[@]}" Probe/Tests/NotebookConcurrency/main.swift
run_test notebook-search-tests -parse-as-library "${notebook[@]}" Probe/Sources/NotebookMenuSelection.swift Probe/Sources/NotebookSearch.swift Probe/Tests/NotebookSearch/main.swift
run_test notebook-search-async-tests -parse-as-library "${notebook[@]}" Probe/Sources/NotebookSearch.swift Probe/Sources/NotebookSearchCoordinator.swift Probe/Tests/NotebookSearchAsync/main.swift
run_test notebook-review-tests -parse-as-library "${notebook[@]}" Probe/Sources/NotebookReviewSession.swift Probe/Tests/NotebookReview/main.swift
run_test notebook-export-tests -parse-as-library "${notebook[@]}" Probe/Sources/NotebookExport.swift Probe/Sources/NotebookReviewSession.swift Probe/Sources/NotebookCardExport.swift Probe/Tests/NotebookExport/main.swift
run_test notebook-import-tests -parse-as-library "${notebook[@]}" Probe/Sources/NotebookExport.swift Probe/Sources/NotebookReviewSession.swift Probe/Sources/NotebookCardExport.swift Probe/Tests/NotebookImport/main.swift
run_test notebook-import-async-tests -parse-as-library "${notebook[@]}" Probe/Sources/NotebookImportCoordinator.swift Probe/Tests/NotebookImportAsync/main.swift
run_test notebook-card-export-tests -parse-as-library "${notebook[@]}" Probe/Sources/NotebookReviewSession.swift Probe/Sources/NotebookCardExport.swift Probe/Sources/NotebookExport.swift Probe/Tests/NotebookCardExport/main.swift
run_test speech-tests -parse-as-library Probe/Sources/SelectedTextLimit.swift Probe/Sources/SpeechPlayback.swift Probe/Sources/SystemSpeechEngine.swift Probe/Tests/Speech/main.swift
run_test geometry-tests Probe/Sources/PopupGeometry.swift Probe/Tests/Geometry/main.swift
run_test dismissal-tests Probe/Sources/PopupDismissalState.swift Probe/Tests/Dismissal/main.swift
run_test mouse-event-tests Probe/Sources/PopupMouseEvent.swift Probe/Sources/PopupDismissalState.swift Probe/Tests/MouseEvent/main.swift -framework AppKit
run_test home-tests Probe/Sources/HomeReading.swift Probe/Tests/Home/main.swift
run_test onboarding-tests Probe/Sources/OnboardingPolicy.swift Probe/Sources/DiagnosticPolling.swift Probe/Tests/Onboarding/main.swift
run_test selection-tests Probe/Sources/SelectedTextLimit.swift Probe/Sources/SelectionExtraction.swift Probe/Tests/Selection/main.swift
run_test browser-copy-tests Probe/Sources/SelectedTextLimit.swift Probe/Sources/Analysis.swift Probe/Sources/BrowserCopyFallback.swift Probe/Sources/SelectionCapturePermit.swift Probe/Sources/SelectionCommand.swift Probe/Tests/BrowserCopy/main.swift -framework AppKit -framework ApplicationServices
run_test clipboard-tests -parse-as-library Probe/Sources/SelectedTextLimit.swift Probe/Sources/ClipboardSelectionTransaction.swift Probe/Tests/Clipboard/main.swift -framework AppKit
run_test selection-command-tests Probe/Sources/SelectionCapturePermit.swift Probe/Sources/SelectionCommand.swift Probe/Tests/SelectionCommand/main.swift -framework AppKit -framework ApplicationServices -framework Carbon
run_test deferred-trigger-tests Probe/Sources/DeferredCaptureTriggerState.swift Probe/Sources/PopupDismissalState.swift Probe/Tests/DeferredTrigger/main.swift
run_test capture-cancellation-tests Probe/Sources/SelectedTextLimit.swift Probe/Sources/SelectionCapturePermit.swift Probe/Sources/SelectionExtraction.swift Probe/Tests/CaptureCancellation/main.swift
