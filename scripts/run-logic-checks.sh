#!/bin/bash
# FoodAR macOS logic checks. Needs only Command Line Tools (plain swiftc, no Xcode, no XCTest).
#
# Compiles the Foundation-only app sources that exist right now together with
# Tests/LogicChecks/*.swift into one executable under build/ (outside FoodAR/), runs it,
# and prints PASS / FAIL / SKIP per check. A group whose app source does not exist yet is
# reported as SKIPPED (NOT YET PRESENT) and its check files are not compiled.
# If the combined build fails, each group is rebuilt alone so one broken file does not
# hide the results of the others (and a cross-file conflict is reported as such).
#
# Usage:  scripts/run-logic-checks.sh [--strict]
#   --strict  also fail (exit 2) when a group or check was skipped. Use at the final gate.
# Env:    FOODAR_APP_ROOT          directory that contains FoodAR/ (default: repo root)
#         FOODAR_CHECKS_BUILD_DIR  build/scratch output (default: <repo>/build/logic-checks)
#         SWIFTC                   compiler (default: swiftc)
# Exit:   0 = every check that ran passed; 1 = FAIL, crash, compile error or import violation;
#         2 = (--strict only) nothing failed but something was skipped.

set -u

STRICT=0
for arg in "$@"; do
    case "$arg" in
        --strict) STRICT=1 ;;
        -h|--help) sed -n '2,19p' "$0"; exit 0 ;;
        *) echo "unknown argument: $arg" >&2; exit 64 ;;
    esac
done

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
REPO_ROOT=$(cd "$SCRIPT_DIR/.." && pwd)
APP_ROOT=${FOODAR_APP_ROOT:-$REPO_ROOT}
SRC="$APP_ROOT/FoodAR"
CHECKS_DIR="$REPO_ROOT/Tests/LogicChecks"
BUILD_DIR=${FOODAR_CHECKS_BUILD_DIR:-$REPO_ROOT/build/logic-checks}
WORK_DIR="$BUILD_DIR/work"
SWIFTC=${SWIFTC:-swiftc}

case "$BUILD_DIR" in
    "$SRC"|"$SRC"/*) echo "refusing to build inside $SRC (everything there is compiled into the app)" >&2; exit 64 ;;
esac

if ! command -v "$SWIFTC" >/dev/null 2>&1; then
    echo "swiftc not found. Install Command Line Tools: xcode-select --install" >&2
    exit 1
fi
if [ ! -d "$SRC" ]; then
    echo "app sources not found at $SRC" >&2
    exit 1
fi

mkdir -p "$BUILD_DIR"
rm -rf "$WORK_DIR"

ALL_GROUPS="selection truescale dish menu swipe"

group_title() {
    case "$1" in
        selection) echo "SelectionSequencer" ;;
        truescale) echo "TrueScale" ;;
        dish)      echo "Dish presentation" ;;
        menu)      echo "MenuRepository + manifest assets" ;;
        swipe)     echo "SwipeClassifier" ;;
    esac
}
group_owner() {
    case "$1" in
        selection) echo "Lead" ;;
        truescale) echo "A (AR)" ;;
        dish|menu) echo "C (Data)" ;;
        swipe)     echo "B (UI)" ;;
    esac
}
group_flag() {
    case "$1" in
        selection) echo "CHECK_SELECTION" ;;
        truescale) echo "CHECK_TRUESCALE" ;;
        dish)      echo "CHECK_DISH" ;;
        menu)      echo "CHECK_MENU" ;;
        swipe)     echo "CHECK_SWIPE" ;;
    esac
}
# Check files (relative to Tests/LogicChecks), one per line.
group_checks() {
    case "$1" in
        selection) echo "SelectionSequencerChecks.swift" ;;
        truescale) echo "TrueScaleChecks.swift" ;;
        dish)      printf '%s\n' MenuFixtures.swift DishPresentationChecks.swift ;;
        menu)      printf '%s\n' MenuFixtures.swift MenuRepositoryChecks.swift ManifestAssetChecks.swift ;;
        swipe)     echo "SwipeClassifierChecks.swift" ;;
    esac
}
models_sources() {
    local f
    for f in "$SRC"/Models/*.swift; do [ -f "$f" ] && echo "$f"; done
}
# App sources (absolute), one per line. Only meaningful when the group is present.
group_sources() {
    case "$1" in
        selection) echo "$SRC/Features/Experience/SelectionSequencer.swift" ;;
        truescale) echo "$SRC/Features/AR/TrueScale.swift" ;;
        dish)      models_sources; [ -f "$SRC/Data/MenuRepository.swift" ] && echo "$SRC/Data/MenuRepository.swift" ;;
        menu)      models_sources; echo "$SRC/Data/MenuRepository.swift" ;;
        swipe)     echo "$SRC/Design/SwipeClassifier.swift" ;;
    esac
    return 0
}
# Prints nothing when the group can run, otherwise the reason it is skipped.
group_missing() {
    case "$1" in
        selection) [ -f "$SRC/Features/Experience/SelectionSequencer.swift" ] || echo "FoodAR/Features/Experience/SelectionSequencer.swift" ;;
        truescale) [ -f "$SRC/Features/AR/TrueScale.swift" ] || echo "FoodAR/Features/AR/TrueScale.swift" ;;
        dish)
            if [ -z "$(models_sources)" ]; then
                echo "FoodAR/Models/*.swift"
            elif ! grep -qs 'func formattedPrice' $(models_sources) "$SRC/Data/MenuRepository.swift"; then
                echo "Dish extension (func formattedPrice) in FoodAR/Models/ or FoodAR/Data/MenuRepository.swift"
            fi ;;
        menu)
            if [ -z "$(models_sources)" ]; then
                echo "FoodAR/Models/*.swift"
            elif [ ! -f "$SRC/Data/MenuRepository.swift" ]; then
                echo "FoodAR/Data/MenuRepository.swift"
            fi ;;
        swipe)     [ -f "$SRC/Design/SwipeClassifier.swift" ] || echo "FoodAR/Design/SwipeClassifier.swift" ;;
    esac
    return 0
}

# ---------------------------------------------------------------- discovery
echo "FoodAR logic checks (macOS, swiftc only)"
echo "compiler:  $("$SWIFTC" --version 2>&1 | head -n 1)"
echo "app root:  $APP_ROOT"
echo "build dir: $BUILD_DIR"
echo ""

ACTIVE=""
SKIPPED_GROUPS=""
for g in $ALL_GROUPS; do
    missing=$(group_missing "$g")
    if [ -z "$missing" ]; then
        ACTIVE="$ACTIVE $g"
        echo "GROUP  $(group_title "$g") [owner $(group_owner "$g")]: ACTIVE"
    else
        SKIPPED_GROUPS="$SKIPPED_GROUPS $g"
        echo "GROUP  $(group_title "$g") [owner $(group_owner "$g")]: SKIPPED (NOT YET PRESENT: $missing)"
    fi
done

# Unique, ordered list of source files for a set of groups (newline-separated).
sources_for() {
    {
        echo "$CHECKS_DIR/CheckSupport.swift"
        echo "$CHECKS_DIR/main.swift"
        [ -f "$SRC/Contracts/ExperienceContracts.swift" ] && echo "$SRC/Contracts/ExperienceContracts.swift"
        local g c
        for g in "$@"; do
            group_sources "$g"
            for c in $(group_checks "$g"); do echo "$CHECKS_DIR/$c"; done
        done
    } | awk 'NF && !seen[$0]++'
}

flags_for() {
    local g
    for g in "$@"; do printf -- '-D\n%s\n' "$(group_flag "$g")"; done
}

# ---------------------------------------------------------------- import lint
# The app sources compiled here must stay Foundation/simd/CoreGraphics-only (no UIKit/SwiftUI/RealityKit/ARKit).
LINT_FAILS=0
echo ""
echo "== Import lint (Foundation/simd/CoreGraphics only)"
if [ -n "$ACTIVE" ]; then
    # shellcheck disable=SC2086
    for f in $(sources_for $ACTIVE | grep -v "^$CHECKS_DIR/"); do
        rel=${f#"$APP_ROOT"/}
        if [ ! -f "$f" ]; then
            echo "  FAIL  $rel is missing"
            LINT_FAILS=$((LINT_FAILS + 1))
            continue
        fi
        bad=$(grep -E '^[[:space:]]*(@[A-Za-z_]+[[:space:]]+)*import[[:space:]]' "$f" \
            | sed -E 's/^[[:space:]]*(@[A-Za-z_]+[[:space:]]+)*import[[:space:]]+((typealias|struct|class|enum|protocol|let|var|func)[[:space:]]+)?([A-Za-z_][A-Za-z0-9_]*).*/\4/' \
            | grep -vxE 'Foundation|simd|CoreGraphics' | tr '\n' ' ')
        if [ -n "$bad" ]; then
            echo "  FAIL  $rel imports: $bad(must stay Foundation/simd/CoreGraphics-only to be checkable on macOS)"
            LINT_FAILS=$((LINT_FAILS + 1))
        else
            echo "  PASS  $rel"
        fi
    done
else
    echo "  (no active groups)"
fi

# ---------------------------------------------------------------- build + run
TOTAL_PASS=0
TOTAL_FAIL=0
TOTAL_SKIP=0
COMPILE_FAILED_GROUPS=""
CRASHED=""
RAN_GROUPS=""
FAIL_LINES=""

# compile <binary> <log> <groups...>
compile() {
    local bin=$1 log=$2
    shift 2
    local srcs=() flags=() line
    while IFS= read -r line; do srcs+=("$line"); done < <(sources_for "$@")
    while IFS= read -r line; do flags+=("$line"); done < <(flags_for "$@")
    "$SWIFTC" -swift-version 5 -module-name FoodARLogicChecks -Onone -diagnostic-style llvm \
        -module-cache-path "$BUILD_DIR/ModuleCache" \
        "${flags[@]}" "${srcs[@]}" -o "$bin" >"$log" 2>&1
}

# run_binary <binary> <log> <label>
run_binary() {
    local bin=$1 log=$2 label=$3 status result p f s
    "$bin" "$APP_ROOT" "$WORK_DIR" >"$log" 2>&1
    status=$?
    grep -v '^RESULT ' "$log"
    result=$(grep '^RESULT ' "$log" | tail -n 1)
    if [ -z "$result" ]; then
        echo "  FAIL  $label: check binary crashed (exit $status) before finishing; see $log"
        CRASHED="$CRASHED $label"
        TOTAL_FAIL=$((TOTAL_FAIL + 1))
        FAIL_LINES="$FAIL_LINES
  FAIL  $label: check binary crashed (exit $status)"
        return
    fi
    p=$(echo "$result" | sed -E 's/.*passed=([0-9]+).*/\1/')
    f=$(echo "$result" | sed -E 's/.*failed=([0-9]+).*/\1/')
    s=$(echo "$result" | sed -E 's/.*skipped=([0-9]+).*/\1/')
    TOTAL_PASS=$((TOTAL_PASS + p))
    TOTAL_FAIL=$((TOTAL_FAIL + f))
    TOTAL_SKIP=$((TOTAL_SKIP + s))
    if [ "$f" -gt 0 ]; then
        FAIL_LINES="$FAIL_LINES
$(grep '^  FAIL ' "$log")"
    fi
}

# run_isolated: rebuild and run each active group alone (used after a combined compile failure or crash).
run_isolated() {
    local g gbin glog
    for g in $ACTIVE; do
        gbin="$BUILD_DIR/FoodARLogicChecks-$g"
        glog="$BUILD_DIR/compile-$g.log"
        if compile "$gbin" "$glog" "$g"; then
            RAN_GROUPS="$RAN_GROUPS $g"
            run_binary "$gbin" "$BUILD_DIR/run-$g.log" "$g"
        else
            COMPILE_FAILED_GROUPS="$COMPILE_FAILED_GROUPS $g"
            echo ""
            echo "== $(group_title "$g")  (owner: $(group_owner "$g"))"
            echo "  FAIL  COMPILE: $(group_title "$g") does not compile against the frozen contract. First errors:"
            grep -E 'error:' "$glog" | head -n 15 | sed 's/^/    /'
            echo "    Full log: $glog"
            FAIL_LINES="$FAIL_LINES
  FAIL  COMPILE $(group_title "$g") [owner $(group_owner "$g")] -- see $glog"
        fi
    done
}

if [ -n "$ACTIVE" ]; then
    BIN="$BUILD_DIR/FoodARLogicChecks"
    LOG="$BUILD_DIR/compile.log"
    echo ""
    echo "== Compiling active groups together:$ACTIVE"
    # shellcheck disable=SC2086
    if compile "$BIN" "$LOG" $ACTIVE; then
        grep -E 'warning:' "$LOG" | sed 's/^/  /' | head -n 20
        run_binary "$BIN" "$BUILD_DIR/run.log" "combined"
        if [ -n "$CRASHED" ]; then
            echo ""
            echo "  Combined run crashed; re-running each group alone so the crash does not hide the others."
            echo "  (Results above this line are discarded from the totals.)"
            TOTAL_PASS=0; TOTAL_FAIL=0; TOTAL_SKIP=0; FAIL_LINES=""; CRASHED=""
            run_isolated
        else
            RAN_GROUPS=$ACTIVE
        fi
    else
        echo "  COMPILE FAIL (combined). First errors:"
        grep -E 'error:' "$LOG" | head -n 25 | sed 's/^/    /'
        echo "  Full log: $LOG"
        echo "  Rebuilding each group alone to isolate the failure..."
        run_isolated
        if [ -z "$COMPILE_FAILED_GROUPS" ]; then
            COMPILE_FAILED_GROUPS=" cross-file-conflict"
            echo ""
            echo "== Cross-file conflict"
            echo "  FAIL  every group compiles alone but not together: cross-file conflict (duplicate declarations?). See $LOG"
            FAIL_LINES="$FAIL_LINES
  FAIL  cross-file conflict between app sources -- see $LOG"
        fi
    fi
fi

# ---------------------------------------------------------------- summary
echo ""
echo "==================== SUMMARY ===================="
for g in $ALL_GROUPS; do
    state="SKIPPED (NOT YET PRESENT)"
    case " $RAN_GROUPS " in *" $g "*) state="RAN" ;; esac
    case " $CRASHED " in *" $g "*) state="CRASHED" ;; esac
    case " $COMPILE_FAILED_GROUPS " in *" $g "*) state="COMPILE FAIL" ;; esac
    printf '  %-34s %-10s %s\n' "$(group_title "$g")" "[$(group_owner "$g")]" "$state"
done
echo "  checks: $TOTAL_PASS passed, $TOTAL_FAIL failed, $TOTAL_SKIP skipped"
echo "  import lint violations: $LINT_FAILS"
if [ -n "$FAIL_LINES" ]; then
    echo "  failures:"
    echo "$FAIL_LINES" | sed '/^$/d' | sed 's/^  /    /'
fi

EXIT=0
if [ "$TOTAL_FAIL" -gt 0 ] || [ "$LINT_FAILS" -gt 0 ] || [ -n "$COMPILE_FAILED_GROUPS" ] || [ -n "$CRASHED" ]; then
    EXIT=1
elif [ "$STRICT" -eq 1 ] && { [ -n "$SKIPPED_GROUPS" ] || [ "$TOTAL_SKIP" -gt 0 ]; }; then
    EXIT=2
fi
case $EXIT in
    0) echo "RESULT: PASS$( [ -n "$SKIPPED_GROUPS" ] || [ "$TOTAL_SKIP" -gt 0 ] && echo ' (with skips; run --strict at the final gate)')" ;;
    1) echo "RESULT: FAIL" ;;
    2) echo "RESULT: INCOMPLETE (--strict: skipped groups/checks)" ;;
esac
exit $EXIT
