#!/usr/bin/env bash
# Start wyze-bridge locally on Windows/Git Bash with ./local paths.
# Loads .env.dev automatically when the file exists.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

mkdir -p local/config local/snapshots local/recordings

# Use a local ffmpeg when present (needed by gwell-proxy and recording).
if [ -x "$ROOT/local/bin/ffmpeg.exe" ]; then
    export PATH="$ROOT/local/bin:$PATH"
fi

# Load credentials and options. CRLF is stripped so Windows-edited files work.
if [ -f .env.dev ]; then
    set -a
    # shellcheck disable=SC1090
    . <(tr -d '\r' < .env.dev)
    set +a
fi

# Local dev paths. Defaults match cycle.sh; .env.dev can override them.
export STATE_DIR="${STATE_DIR:-$ROOT/local/config}"
export SNAPSHOT_PATH="${SNAPSHOT_PATH:-$ROOT/local/snapshots/{cam_name}/%Y-%m-%d}"
export RECORD_PATH="${RECORD_PATH:-$ROOT/local/recordings/{cam_name}/%Y/%m/%d}"

exec ./wyze-bridge.exe
