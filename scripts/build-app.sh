#!/usr/bin/env bash
# Builds build/NotchMio.app.
#
#   scripts/build-app.sh                 release build for this Mac's architecture, ad-hoc signed
#   UNIVERSAL=1 scripts/build-app.sh     arm64 + x86_64
#   SKIP_ADAPTER=1 scripts/build-app.sh  without mediaremote-adapter (now playing falls back to AppleScript)
#   SIGN_IDENTITY="Developer ID Application: ..." scripts/build-app.sh   hardened runtime + real signature
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CONFIG="${CONFIG:-release}"
ARCH_FLAGS=()
if [ "${UNIVERSAL:-0}" = "1" ]; then
    ARCH_FLAGS=(--arch arm64 --arch x86_64)
fi

echo "==> Compiling ($CONFIG)"
swift build -c "$CONFIG" ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"}
BIN_DIR="$(swift build -c "$CONFIG" ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} --show-bin-path)"

APP="$ROOT/build/NotchMio.app"
echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Frameworks"
cp "$BIN_DIR/NotchMio" "$APP/Contents/MacOS/NotchMio"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp LICENSE "$APP/Contents/Resources/LICENSE.txt"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$APP/Contents/Info.plist"
fi

if [ -n "${VERSION:-}" ]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$APP/Contents/Info.plist"
fi
if [ -n "${BUILD_NUMBER:-}" ]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"
fi

if [ "${SKIP_ADAPTER:-0}" != "1" ]; then
    echo "==> Bundling mediaremote-adapter"
    "$ROOT/scripts/fetch-adapter.sh"
    ADAPTER="$ROOT/vendor/mediaremote-adapter"
    cp -R "$ADAPTER/build/MediaRemoteAdapter.framework" "$APP/Contents/Frameworks/"
    cp "$ADAPTER/bin/mediaremote-adapter.pl" "$APP/Contents/Resources/"
    mkdir -p "$APP/Contents/Resources/ThirdParty"
    cp "$ADAPTER/LICENSE" "$APP/Contents/Resources/ThirdParty/mediaremote-adapter-LICENSE.txt"
fi

echo "==> Signing"
IDENTITY="${SIGN_IDENTITY:--}"
SIGN_FLAGS=(--force --sign "$IDENTITY")
if [ "$IDENTITY" != "-" ]; then
    SIGN_FLAGS+=(--options runtime --timestamp)
fi
if [ -d "$APP/Contents/Frameworks/MediaRemoteAdapter.framework" ]; then
    codesign "${SIGN_FLAGS[@]}" "$APP/Contents/Frameworks/MediaRemoteAdapter.framework"
fi
codesign "${SIGN_FLAGS[@]}" --entitlements Resources/NotchMio.entitlements "$APP"
codesign --verify --strict "$APP"

echo "==> Done: $APP"
