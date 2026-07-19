#!/bin/bash
#
# Builds MacVisualizer with the Swift toolchain, assembles a proper .app bundle
# (needed for a stable bundle identifier + Screen Recording permission), ad-hoc
# code-signs it, and optionally launches it.
#
# Usage:
#   ./build.sh          # build + assemble + sign
#   ./build.sh run      # build + assemble + sign + launch
#
set -euo pipefail

APP_NAME="MacVisualizer"
BUNDLE_ID="com.sree.macvisualizer"
CONFIG="release"
ROOT="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="$ROOT/build/${APP_NAME}.app"
BIN="$ROOT/.build/${CONFIG}/${APP_NAME}"

echo "==> Building (${CONFIG})…"
swift build -c "${CONFIG}"

echo "==> Assembling ${APP_NAME}.app…"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

cp "$BIN" "$APP_DIR/Contents/MacOS/${APP_NAME}"

cat > "$APP_DIR/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>Mac Visualizer</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleVersion</key>
    <string>1.0</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>MacVisualizer</string>
</dict>
</plist>
PLIST

# Prefer a stable self-signed identity so macOS keeps the Screen Recording
# permission across rebuilds. Fall back to ad-hoc if it isn't installed.
SIGN_ID="MacVisualizer Dev"
if security find-identity -p codesigning 2>/dev/null | grep -q "$SIGN_ID"; then
    echo "==> Code signing with stable identity '${SIGN_ID}'…"
    codesign --force --deep --sign "$SIGN_ID" --identifier "$BUNDLE_ID" "$APP_DIR"
else
    echo "==> Ad-hoc code signing (no stable identity found)…"
    codesign --force --deep --sign - "$APP_DIR" >/dev/null 2>&1 || \
        codesign --force --sign - "$APP_DIR"
fi

echo "==> Done: $APP_DIR"

if [[ "${1:-}" == "run" ]]; then
    echo "==> Launching…"
    # Kill any previous instance so permission/state is fresh.
    pkill -x "${APP_NAME}" >/dev/null 2>&1 || true
    open "$APP_DIR"
fi
