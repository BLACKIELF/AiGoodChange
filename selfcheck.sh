#!/bin/bash
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="${QUICKTOGGLE_BUILD_DIR:-$DIR/build/checks}"
if [ "${QUICKTOGGLE_PREVIEW:-0}" = "1" ] && [ -z "${QUICKTOGGLE_BUILD_DIR:-}" ]; then
  BUILD_DIR="$DIR/build/checks-preview"
fi
APP="$BUILD_DIR/AiGoodChange.app"
BIN="$APP/Contents/MacOS/QuickToggle"

VERSION="$(tr -d '[:space:]' < "$DIR/VERSION")"
BUILD_NUM="$(tr -d '[:space:]' < "$DIR/BUILD_NUMBER")"

echo "=== AiGoodChange $VERSION (build $BUILD_NUM) 自检 ==="
QUICKTOGGLE_BUILD_DIR="$BUILD_DIR" bash "$DIR/build.sh"
/usr/bin/codesign --verify --deep --strict "$APP"

PLIST_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist" 2>/dev/null)"
PLIST_BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Contents/Info.plist" 2>/dev/null)"
if [ "$PLIST_VERSION" != "$VERSION" ] || [ "$PLIST_BUILD" != "$BUILD_NUM" ]; then
  echo "版本不一致：VERSION=$VERSION/$BUILD_NUM，Info.plist=$PLIST_VERSION/$PLIST_BUILD" >&2
  exit 1
fi
echo "版本一致性: $VERSION (build $BUILD_NUM) ✓"
"$BIN" --self-test
"$BIN" --smoke-test
"$BIN" --ui-smoke-test

"$BIN" --idle-measure
echo "AiGoodChange 自检全部通过"
