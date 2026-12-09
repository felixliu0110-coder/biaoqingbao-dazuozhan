#!/usr/bin/env bash
set -euo pipefail

if [[ $# -eq 0 ]]; then
  echo "usage: run-godot-checked.sh <godot arguments...>" >&2
  exit 2
fi

log_file="$(mktemp)"
trap 'rm -f "$log_file"' EXIT

set +e
godot --headless --path . "$@" 2>&1 | tee "$log_file"
godot_status="${PIPESTATUS[0]}"
set -e

if [[ "$godot_status" -ne 0 ]]; then
  exit "$godot_status"
fi

if grep -E '^(SCRIPT ERROR:|ERROR:)' "$log_file"; then
  echo "Godot emitted script/runtime errors despite a zero exit code." >&2
  exit 1
fi
