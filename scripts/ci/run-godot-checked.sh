#!/usr/bin/env bash
set -euo pipefail

if [[ $# -eq 0 ]]; then
  echo "usage: run-godot-checked.sh <godot arguments...>" >&2
  exit 2
fi

log_file="$(mktemp)"
trap 'rm -f "$log_file"' EXIT

set +e
timeout --signal=TERM --kill-after=10s "${GODOT_TIMEOUT_SECONDS:-90}s" godot --headless --path . "$@" 2>&1 | tee "$log_file"
godot_status="${PIPESTATUS[0]}"
if [[ "$godot_status" -eq 124 ]]; then
  echo "Godot exceeded the per-process limit of ${GODOT_TIMEOUT_SECONDS:-90}s." >&2
elif [[ "$godot_status" -eq 137 ]]; then
  echo "Godot did not stop after timeout; the process was force-killed." >&2
fi
set -e

if [[ "$godot_status" -ne 0 ]]; then
  exit "$godot_status"
fi

if grep -E '^(SCRIPT ERROR:|ERROR:)' "$log_file"; then
  echo "Godot emitted script/runtime errors despite a zero exit code." >&2
  exit 1
fi
