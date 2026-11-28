#!/bin/bash
# FoodAR simulator build check (QA). Needs full Xcode, not just Command Line Tools.
#
# Prints the Xcode version and project schemes, then builds scheme FoodAR for
# 'generic/platform=iOS Simulator' with CODE_SIGNING_ALLOWED=NO into a QA-only
# DerivedData folder (build/DerivedData-qa) so it never collides with the lead's builds.
# This proves the app COMPILES. It does not install anything, touch signing, or prove AR works.
#
# Usage:  scripts/build.sh [--clean]
#   --clean   run 'clean build' instead of 'build'
# Env:    DEVELOPER_DIR   point at Xcode without sudo, e.g.
#                         DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer scripts/build.sh
# Exit:   0 build succeeded; 1 build failed; 2 Xcode not installed / not selected.

set -u
set -o pipefail

ACTION="build"
for arg in "$@"; do
    case "$arg" in
        --clean) ACTION="clean build" ;;
        -h|--help) sed -n '2,14p' "$0"; exit 0 ;;
        *) echo "unknown argument: $arg" >&2; exit 64 ;;
    esac
done

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
REPO_ROOT=$(cd "$SCRIPT_DIR/.." && pwd)
PROJECT="$REPO_ROOT/FoodAR.xcodeproj"
SCHEME="FoodAR"
DESTINATION="generic/platform=iOS Simulator"
DERIVED_DATA="$REPO_ROOT/build/DerivedData-qa"
LOG="$REPO_ROOT/build/qa-build.log"

DEV_DIR=$(xcode-select -p 2>/dev/null || true)
if [ -z "$DEV_DIR" ] || [[ "$DEV_DIR" == *CommandLineTools* ]] || ! command -v xcodebuild >/dev/null 2>&1 \
    || ! xcodebuild -version >/dev/null 2>&1; then
    echo "ERROR: Xcode not installed (or not selected)." >&2
    echo "  xcode-select -p -> ${DEV_DIR:-<nothing>}" >&2
    found=$(ls -d /Applications/Xcode*.app 2>/dev/null | head -n 1)
    if [ -n "$found" ]; then
        echo "  Found $found but it is not the active developer directory. Either:" >&2
        echo "    DEVELOPER_DIR=$found/Contents/Developer $0" >&2
        echo "    sudo xcode-select -s $found/Contents/Developer   (changes the machine-wide default)" >&2
    else
        echo "  Install Xcode from the App Store, open it once to finish installing components, then re-run." >&2
    fi
    echo "  Until then, run the macOS logic checks instead: scripts/run-logic-checks.sh" >&2
    exit 2
fi

if [ ! -d "$PROJECT" ]; then
    echo "ERROR: $PROJECT not found" >&2
    exit 1
fi

mkdir -p "$REPO_ROOT/build"

echo "== xcodebuild -version"
xcodebuild -version || exit 1
echo ""
echo "== xcodebuild -list -project FoodAR.xcodeproj"
xcodebuild -list -project "$PROJECT" || exit 1
echo ""
echo "== Simulator SDKs"
xcodebuild -showsdks 2>/dev/null | grep -i 'simulator' || echo "  (no iOS Simulator SDK listed: install the iOS platform in Xcode > Settings > Components)"
echo ""

CMD=(xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Debug
     -destination "$DESTINATION" -derivedDataPath "$DERIVED_DATA"
     CODE_SIGNING_ALLOWED=NO $ACTION)
echo "== ${CMD[*]}"
echo "   (full log: $LOG)"
START=$(date +%s)
"${CMD[@]}" 2>&1 | tee "$LOG" | grep -E '(error|warning):|BUILD (SUCCEEDED|FAILED)|\*\* ' | head -n 200
STATUS=${PIPESTATUS[0]}
END=$(date +%s)

echo ""
echo "== Result after $((END - START)) s"
WARNINGS=$(grep -cE ' warning: ' "$LOG" || true)
ERRORS=$(grep -cE ' error: ' "$LOG" || true)
echo "  warnings: $WARNINGS   errors: $ERRORS"
APP=$(find "$DERIVED_DATA/Build/Products" -maxdepth 2 -name 'FoodAR.app' -type d 2>/dev/null | head -n 1)
if [ "$STATUS" -eq 0 ]; then
    echo "  BUILD SUCCEEDED (simulator, unsigned). This is a compile check, not AR verification."
    if [ -n "$APP" ]; then
        echo "  App bundle: $APP"
        echo "  Bundled 3D models / manifest:"
        find "$APP" -maxdepth 1 \( -name '*.usdz' -o -name '*.json' -o -name 'Assets.car' \) -exec ls -lh {} \; | awk '{print "    " $5 "  " $NF}'
    fi
    exit 0
fi
echo "  BUILD FAILED (xcodebuild exit $STATUS). First errors:"
grep -E ' error: ' "$LOG" | head -n 20 | sed 's/^/    /'
exit 1
