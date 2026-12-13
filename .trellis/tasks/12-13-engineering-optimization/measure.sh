#!/bin/bash
# Replay one bounded synthetic measurement with the current production sources.
set -euo pipefail
task="$(cd "$(dirname "$0")" && pwd)"
root="$task"
while [[ "$root" != / && ! -f "$root/Probe/build.sh" ]]; do root="$(dirname "$root")"; done
[[ -f "$root/Probe/build.sh" ]] || exit 2
cd "$root"
out="$root/.build/engineering-optimization-tests"
mkdir -p "$out/module-cache"
run="$(mktemp -d "$out/measure.XXXXXX")"
trap 'rm -rf "$run"' EXIT
model=(Probe/Sources/{SelectedTextLimit,Analysis,Storage,NotebookImport}.swift)
args=()
name="${1:-}"
case "$name" in
    sort-cancel) model+=(Probe/Sources/{NotebookSearch,NotebookSearchCoordinator}.swift) ;;
    comparison)
        # Expose the comparison copy only in this run's temporary source.
        sed 's/private static func comparisonForm(/static func comparisonForm(/' Probe/Sources/Analysis.swift > "$run/Analysis.swift"
        model[1]="$run/Analysis.swift"
        args=(diff) ;;
    base|reload|store|import|fence) ;;
    text|csv|coverage)
        model+=(Probe/Sources/{NotebookReviewSession,NotebookCardExport,NotebookExport}.swift)
        if [[ "$name" == coverage ]]; then args=(100000); fi ;;
    display) args=(50000) ;;
    deck|review) model+=(Probe/Sources/NotebookReviewSession.swift) ;;
    *) echo "Choose sort-cancel, comparison, base, reload, store, import, fence, text, csv, coverage, display, deck or review." >&2; exit 2 ;;
esac
nice -n 10 swiftc -whole-module-optimization -Onone -parse-as-library -warnings-as-errors \
    -module-cache-path "$out/module-cache" "${model[@]}" "$task/$name-bench.swift" -o "$run/sample"
nice -n 10 /usr/bin/time -l "$run/sample" ${args[@]+"${args[@]}"}
