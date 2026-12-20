#!/usr/bin/env bash
# Builds mediaremote-adapter (BSD-3-Clause, https://github.com/ungive/mediaremote-adapter),
# which NotchMio uses to read now-playing data on macOS 15.4 and later. Needs cmake (brew install cmake).
set -euo pipefail

REPO="https://github.com/ungive/mediaremote-adapter.git"
# Pinned for reproducible builds. Update deliberately after testing.
COMMIT="9e9dcbe4f05e322a35e818c256b3e960c3a74f28"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/vendor/mediaremote-adapter"
BUILD="$SRC/build"

if [ -d "$BUILD/MediaRemoteAdapter.framework" ] && [ "$(git -C "$SRC" rev-parse HEAD 2>/dev/null)" = "$COMMIT" ]; then
    echo "mediaremote-adapter already built at $COMMIT"
    exit 0
fi

if ! command -v cmake >/dev/null; then
    echo "error: cmake is required to build mediaremote-adapter (brew install cmake)" >&2
    exit 1
fi

rm -rf "$SRC"
mkdir -p "$ROOT/vendor"
git clone --quiet "$REPO" "$SRC"
git -C "$SRC" checkout --quiet "$COMMIT"
cmake -S "$SRC" -B "$BUILD" -DCMAKE_BUILD_TYPE=Release >/dev/null
cmake --build "$BUILD" --config Release
echo "Built $BUILD/MediaRemoteAdapter.framework"
