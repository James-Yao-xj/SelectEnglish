#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
unsigned=false
skip_tests=false
for option in "$@"; do
    case "$option" in
        --unsigned) unsigned=true ;;
        --skip-tests) skip_tests=true ;;
        *) echo "Usage: bash Probe/build.sh [--unsigned] [--skip-tests]" >&2; exit 2 ;;
    esac
done
# Require the same public documents for a direct build and a packaged release.
resources=(LICENSE PRIVACY.md)
for input in Probe/Info.plist "${resources[@]}"; do
    if [[ -L "$input" || ! -f "$input" || ! -s "$input" ]]; then
        echo "Missing or invalid bundle input: $input" >&2
        exit 2
    fi
done
probe_build="$PWD/.build/probe"
probe_app="$probe_build/SelectEnglish.app"
mkdir -p "$probe_build"
# Check the selected compiler before running the offline suite, even on incremental builds.
xcrun swiftc -typecheck - <<'SWIFT'
#if compiler(<5.9)
#error("SelectEnglish requires Swift 5.9 or newer for MainActor.assumeIsolated. Update Xcode or Command Line Tools.")
#else
func checkMainActorAPI() { MainActor.assumeIsolated {} }
#endif
SWIFT
if ! "$skip_tests"; then bash Probe/test.sh; fi
# A fresh staging bundle prevents old resources or runtime data from entering a build.
probe_stage="$(mktemp -d "$probe_build/stage.XXXXXX")"
trap 'rm -rf "$probe_stage"' EXIT
staged_app="$probe_stage/SelectEnglish.app"
mkdir -p "$staged_app/Contents/MacOS" "$staged_app/Contents/Resources"
cp Probe/Info.plist "$staged_app/Contents/Info.plist"
plutil -lint "$staged_app/Contents/Info.plist"
for resource in "${resources[@]}"; do
    cp "$resource" "$staged_app/Contents/Resources/$resource"
done
probe_sdk="$(xcrun --sdk macosx --show-sdk-path)"
for arch in arm64 x86_64; do
    echo "Compiling $arch for macOS 13.0…"
    mkdir -p "$probe_build/module-cache-$arch"
    # One frontend per architecture, retaining debug checks.
    xcrun swiftc -whole-module-optimization -Onone -sdk "$probe_sdk" -target "${arch}-apple-macosx13.0" \
        -module-cache-path "$probe_build/module-cache-$arch" \
        Probe/Sources/*.swift -framework AppKit -framework ApplicationServices \
        -o "$probe_stage/SelectEnglishProbe-$arch"
done
xcrun lipo -create "$probe_stage/SelectEnglishProbe-arm64" "$probe_stage/SelectEnglishProbe-x86_64" \
    -output "$staged_app/Contents/MacOS/SelectEnglishProbe"
xcrun lipo "$staged_app/Contents/MacOS/SelectEnglishProbe" -verify_arch arm64 x86_64
if ! "$unsigned"; then
    codesign --force --sign - --identifier com.selectenglish.probe "$staged_app"
    codesign --verify --strict "$staged_app"
    echo "Development ad-hoc build only: NOT Developer ID signed or notarized."
fi
rm -rf "$probe_app"
mv "$staged_app" "$probe_app"
echo "Built universal app: $probe_app"
