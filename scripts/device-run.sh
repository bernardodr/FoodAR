#!/bin/bash
# Build, sign, install and launch FoodAR on a connected iPhone (lead-owned).
#
# Works WITHOUT the iOS platform/simulator runtime component that Xcode 26 normally
# requires: builds by target (no destination resolution) and installs with devicectl.
# Temporary workaround while that component is missing: the asset catalog is excluded
# (actool needs a simulator runtime) and thumbnails ship as loose PNGs in
# FoodAR/Resources/Thumbnails/. Remove EXCLUDED_SOURCE_FILE_NAMES once the platform
# is installed.
#
# Usage: TEAM_ID=XXXXXXXXXX scripts/device-run.sh [--no-launch]
#        TEAM_ID=XXXXXXXXXX TARGET=FoodARClip scripts/device-run.sh     # the App Clip (paid team only)
# BUNDLE_BASE overrides the app bundle id (the Clip is "<BUNDLE_BASE>.Clip"). Needed when a
# different team already owns com.bernardodr.FoodAR, e.g. BUNDLE_BASE=com.yourname.FoodAR.
set -euo pipefail
cd "$(dirname "$0")/.."

TEAM_ID="${TEAM_ID:?Set TEAM_ID to your Apple Developer team ID (Xcode → Settings → Accounts)}"
TARGET="${TARGET:-FoodAR}"
BUNDLE_BASE="${BUNDLE_BASE:-com.bernardodr.FoodAR}"
case "$TARGET" in
  FoodAR) BUNDLE_ID="$BUNDLE_BASE" ;;
  FoodARClip) BUNDLE_ID="$BUNDLE_BASE.Clip" ;;
  *) echo "TARGET must be FoodAR or FoodARClip" >&2; exit 2 ;;
esac
APP="build/Products/Debug-iphoneos/$TARGET.app"
LOG="build/device-run.log"
mkdir -p build

DEVICE_ID="${DEVICE_ID:-$(xcrun devicectl list devices 2>/dev/null | awk '/connected/ && /iPhone/ {for (i=1;i<=NF;i++) if ($i ~ /^[0-9A-F-]{36}$/) {print $i; exit}}')}"
if [ -z "$DEVICE_ID" ]; then
  echo "No connected iPhone found (xcrun devicectl list devices). Connect and unlock it." >&2
  exit 2
fi
echo "Device: $DEVICE_ID"

echo "Building $TARGET ($BUNDLE_ID, log: $LOG)…"
if ! xcodebuild -project FoodAR.xcodeproj -target "$TARGET" -configuration Debug -sdk iphoneos \
    FOODAR_APP_BUNDLE_ID="$BUNDLE_BASE" \
    SYMROOT=build/Products OBJROOT=build/Intermediates \
    'EXCLUDED_SOURCE_FILE_NAMES=Assets.xcassets' \
    DEVELOPMENT_TEAM="$TEAM_ID" CODE_SIGN_STYLE=Automatic \
    -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
    build > "$LOG" 2>&1; then
  grep -E "error:" "$LOG" | sort -u | head -30 >&2
  echo "BUILD FAILED — see $LOG" >&2
  exit 1
fi
echo "BUILD SUCCEEDED ($(grep -c ': warning:' "$LOG" || true) warnings)"

echo "Installing…"
xcrun devicectl device install app --device "$DEVICE_ID" "$APP" | tail -3

if [ "${1:-}" != "--no-launch" ]; then
  echo "Launching…"
  xcrun devicectl device process launch --terminate-existing --device "$DEVICE_ID" "$BUNDLE_ID" | tail -3
fi
