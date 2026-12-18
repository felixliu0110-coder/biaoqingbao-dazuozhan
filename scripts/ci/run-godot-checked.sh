#!/usr/bin/env bash
set -euo pipefail

# Expected defensive push_error messages emitted by components that report an
# unmet required dependency on purpose; dedicated tests exercise those guards.
# Full-message exact match only — prefix/partial matches are still treated as errors.
#
# 1) scripts/input/touch_controls.gd:48
#    -> tests/input/touch_controls_optional_expression_test.gd
#       (_test_required_dependencies: MissingAdapter / MissingRouter fixtures)
# 2) scripts/world/chapter01_root_overlook.gd:36
#    -> tests/world/motor_snapshot_consumers_test.gd (MSC-10 missing motor_path)
#    -> tests/world/village_to_ancient_tree_path_test.gd (integrated fixture assembly)
readonly EXPECTED_ERROR_TOUCH_CONTROLS="ERROR: TouchControls: InputAdapter or InputRouter path is invalid."
readonly EXPECTED_ERROR_MOTOR_MISSING="ERROR: Chapter01RootOverlook: motor_reference_missing: motor path resolves to no valid CharacterMotor."
readonly EXPECTED_ERROR_MAX_OCCURRENCES=2

# Script-level log file path, kept global so the EXIT cleanup can reach it.
# Initialized empty; created only after argument validation succeeds.
LOG_FILE=""

# classify_godot_log <log_file> -> 0 when the log is clean (allowed defensive
# messages only), 1 otherwise. SCRIPT ERROR: and any unknown ERROR: fail.
classify_godot_log() {
	local log_file="$1"
	local touch_count=0
	local motor_count=0
	local unexpected=0

	if grep -qE '^SCRIPT ERROR:' "$log_file"; then
		echo "Godot emitted a SCRIPT ERROR despite a zero exit code." >&2
		return 1
	fi

	local line
	while IFS= read -r line; do
		if [[ "$line" == "$EXPECTED_ERROR_TOUCH_CONTROLS" ]]; then
			touch_count=$((touch_count + 1))
		elif [[ "$line" == "$EXPECTED_ERROR_MOTOR_MISSING" ]]; then
			motor_count=$((motor_count + 1))
		else
			unexpected=1
			echo "Unexpected ERROR: $line" >&2
		fi
	done < <(grep -E '^ERROR:' "$log_file" || true)

	if [[ "$touch_count" -gt "$EXPECTED_ERROR_MAX_OCCURRENCES" ]]; then
		echo "Expected touch-controls defensive error exceeded its occurrence limit (${EXPECTED_ERROR_MAX_OCCURRENCES})." >&2
		return 1
	fi
	if [[ "$motor_count" -gt "$EXPECTED_ERROR_MAX_OCCURRENCES" ]]; then
		echo "Expected overlook motor_missing defensive error exceeded its occurrence limit (${EXPECTED_ERROR_MAX_OCCURRENCES})." >&2
		return 1
	fi
	if [[ "$unexpected" -eq 1 ]]; then
		echo "Godot emitted an unexpected ERROR despite a zero exit code." >&2
		return 1
	fi
	return 0
}

cleanup() {
	if [[ -n "$LOG_FILE" && -f "$LOG_FILE" ]]; then
		rm -f "$LOG_FILE"
	fi
}

main() {
	if [[ $# -eq 0 ]]; then
		echo "usage: run-godot-checked.sh <godot arguments...>" >&2
		exit 2
	fi

	LOG_FILE="$(mktemp)"
	trap cleanup EXIT

	set +e
	timeout --signal=TERM --kill-after=10s "${GODOT_TIMEOUT_SECONDS:-90}s" godot --headless --path . "$@" 2>&1 | tee "$LOG_FILE"
	local godot_status="${PIPESTATUS[0]}"
	if [[ "$godot_status" -eq 124 ]]; then
		echo "Godot exceeded the per-process limit of ${GODOT_TIMEOUT_SECONDS:-90}s." >&2
	elif [[ "$godot_status" -eq 137 ]]; then
		echo "Godot did not stop after timeout; the process was force-killed." >&2
	fi
	set -e

	if [[ "$godot_status" -ne 0 ]]; then
		exit "$godot_status"
	fi

	classify_godot_log "$LOG_FILE"
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
	main "$@"
fi
