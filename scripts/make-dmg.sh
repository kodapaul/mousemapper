#!/bin/bash
#
# make-dmg.sh — build MouseMapper (Release) and package it into a drag-to-install
# .dmg under dist/. Uses only built-in tools (xcodebuild + hdiutil), no deps.
#
set -euo pipefail

APP_NAME="MouseMapper"
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
XCODE_DIR="$PROJECT_DIR/$APP_NAME"
DIST="$PROJECT_DIR/dist"
PROJ="$XCODE_DIR/$APP_NAME.xcodeproj"

echo "▶ Building $APP_NAME (Release)…"
xcodebuild -project "$PROJ" -scheme "$APP_NAME" -configuration Release \
  -destination 'platform=macOS' build >/dev/null

APP_PATH="$(xcodebuild -project "$PROJ" -scheme "$APP_NAME" -configuration Release \
  -destination 'platform=macOS' -showBuildSettings 2>/dev/null \
  | awk -F' = ' '/ BUILT_PRODUCTS_DIR/{d=$2} / FULL_PRODUCT_NAME/{n=$2} END{print d"/"n}')"
echo "  built: $APP_PATH"

echo "▶ Staging .dmg contents…"
STAGE="$(mktemp -d)"
ditto "$APP_PATH" "$STAGE/$APP_NAME.app"
ln -s /Applications "$STAGE/Applications"   # the drag-to-install shortcut

echo "▶ Creating disk image…"
mkdir -p "$DIST"
DMG="$DIST/$APP_NAME.dmg"
rm -f "$DMG"
hdiutil create -volname "$APP_NAME" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGE"

echo "✅ Done: $DMG"
