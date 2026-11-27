#!/usr/bin/env bash
set -euo pipefail

APP_PATH="${1:-build/Build/Products/Release-iphoneos/OriginalGame.app}"
OUT_TIPA="${2:-OriginalGame.tipa}"
ENTITLEMENTS="Resources/entitlements.plist"

if [ ! -d "$APP_PATH" ]; then
  echo "Error: App bundle not found at $APP_PATH"
  exit 1
fi

WORK_DIR="$(mktemp -d)"
PAYLOAD_DIR="$WORK_DIR/Payload"
mkdir -p "$PAYLOAD_DIR"
cp -R "$APP_PATH" "$PAYLOAD_DIR/OriginalGame.app"

DEST_APP="$PAYLOAD_DIR/OriginalGame.app"
rm -rf "$DEST_APP/_CodeSignature"

if command -v ldid >/dev/null 2>&1; then
  echo "Signing with ldid and $ENTITLEMENTS..."
  ldid -S"$ENTITLEMENTS" "$DEST_APP/OriginalGame"
else
  echo "ldid not found; falling back to ad-hoc codesign..."
  codesign --force --sign - --entitlements "$ENTITLEMENTS" "$DEST_APP"
fi

# Verify Mach-O ARM64, Info.plist, and Assets.car
file "$DEST_APP/OriginalGame"
plutil -lint "$DEST_APP/Info.plist"
ls -la "$DEST_APP/Assets.car"

ABS_OUT="$(cd "$(dirname "$OUT_TIPA")" && pwd)/$(basename "$OUT_TIPA")"
rm -f "$ABS_OUT"
(cd "$WORK_DIR" && zip -qry "$ABS_OUT" Payload)
rm -rf "$WORK_DIR"

echo "Successfully created $ABS_OUT"
unzip -tq "$ABS_OUT"
