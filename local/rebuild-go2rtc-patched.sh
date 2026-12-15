#!/usr/bin/env bash
# Rebuild go2rtc v1.9.14 with the WYZEDB3 doorbell fixes from PR #2399
# (saved in local/pr2399.diff) and install it as ./go2rtc.exe.
#
# Usage (from anywhere):
#   bash local/rebuild-go2rtc-patched.sh
#
# It clones go2rtc into a temp folder, applies the saved patch, builds for
# Windows and copies the result to local/go2rtc-patched.exe. If go2rtc.exe
# is not running, it also replaces ./go2rtc.exe. Stop the bridge first if
# you want it installed in one step.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DIFF="$SCRIPT_DIR/pr2399.diff"
OUT="$SCRIPT_DIR/go2rtc-patched.exe"

if [ ! -f "$DIFF" ]; then
    echo "Missing patch file: $DIFF" >&2
    exit 1
fi

GO="${GO:-$(command -v go || true)}"
if [ -z "$GO" ] && [ -x /c/Users/dwong/sdk/go/bin/go ]; then
    GO=/c/Users/dwong/sdk/go/bin/go
fi
if [ -z "$GO" ]; then
    echo "Go not found. Install Go or set GO=/path/to/go." >&2
    exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Cloning go2rtc v1.9.14..."
git -c advice.detachedHead=false clone --quiet --depth 1 --branch v1.9.14 https://github.com/AlexxIT/go2rtc.git "$TMP/src"

echo "Applying PR #2399 patch..."
git -C "$TMP/src" apply "$DIFF"

echo "Building patched go2rtc.exe..."
(cd "$TMP/src" && GOOS=windows GOARCH=amd64 "$GO" build -buildvcs=false -ldflags "-s -w" -trimpath -o "$OUT" .)

echo "Built: $OUT"
"$OUT" -version

if tasklist //FI "IMAGENAME eq go2rtc.exe" 2>/dev/null | grep -qi "go2rtc.exe"; then
    echo "go2rtc.exe is running. Stop the bridge, then install with:"
    echo "  cp \"$OUT\" \"$ROOT/go2rtc.exe\""
    exit 0
fi

cp "$OUT" "$ROOT/go2rtc.exe"
echo "Installed patched go2rtc.exe at $ROOT/go2rtc.exe"
