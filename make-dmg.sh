#!/bin/bash
#
# Builds MacVisualizer and packages it into a drag-to-install .dmg.
#
set -euo pipefail

APP_NAME="MacVisualizer"
ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/build/${APP_NAME}.app"
STAGE="$ROOT/build/dmg"
DMG="$ROOT/build/${APP_NAME}.dmg"

# Ensure a fresh, signed .app exists.
"$ROOT/build.sh"

echo "==> Staging DMG contents…"
rm -rf "$STAGE" "$DMG"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

echo "==> Creating ${APP_NAME}.dmg…"
hdiutil create \
    -volname "${APP_NAME}" \
    -srcfolder "$STAGE" \
    -ov -format UDZO \
    "$DMG" >/dev/null

rm -rf "$STAGE"
echo "==> Done: $DMG"
