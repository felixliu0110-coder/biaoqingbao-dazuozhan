#!/usr/bin/env bash
# Regression self-test for the expected-defensive-error classifier in
# run-godot-checked.sh. Feeds synthetic logs and asserts the classifier exit code:
#   - SCRIPT ERROR:                 -> fail
#   - known whitelist messages      -> pass
#   - unknown ERROR:                -> fail
#   - whitelist message over limit  -> fail
#   - partial/prefix mismatch       -> fail
#   - whitelist + unknown mix       -> fail
#   - plain WARNING                 -> pass
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=run-godot-checked.sh
source "${SCRIPT_DIR}/run-godot-checked.sh"

failures=0

check() {
	local name="$1" expected="$2" log_content="$3"
	local tmp
	tmp="$(mktemp)"
	printf '%s\n' "$log_content" > "$tmp"
	local actual=0
	classify_godot_log "$tmp" >/dev/null 2>&1 || actual=1
	rm -f "$tmp"
	if [[ "$actual" == "$expected" ]]; then
		echo "PASS: $name"
	else
		echo "FAIL: $name (expected ${expected}, got ${actual})"
		failures=$((failures + 1))
	fi
}

TOUCH="$EXPECTED_ERROR_TOUCH_CONTROLS"
MOTOR="$EXPECTED_ERROR_MOTOR_MISSING"

check "clean log passes" 0 ""
check "plain WARNING passes" 0 "WARNING: Some non-fatal cosmetic note."
check "whitelist touch message passes" 0 "$TOUCH"
check "whitelist motor message passes" 0 "$MOTOR"
check "both whitelist messages within limit pass" 0 "$(printf '%s\n%s\n%s\n%s' "$TOUCH" "$TOUCH" "$MOTOR" "$MOTOR")"
check "SCRIPT ERROR fails" 1 "$(printf 'SCRIPT ERROR: parse failed\n%s' "$MOTOR")"
check "unknown ERROR fails" 1 "ERROR: Some other unexpected runtime failure."
check "whitelist mixed with unknown ERROR fails" 1 "$(printf '%s\n%s' "$TOUCH" "ERROR: Some other unexpected runtime failure.")"
check "touch over limit fails" 1 "$(printf '%s\n%s\n%s' "$TOUCH" "$TOUCH" "$TOUCH")"
check "motor over limit fails" 1 "$(printf '%s\n%s\n%s' "$MOTOR" "$MOTOR" "$MOTOR")"
check "partial touch mismatch fails" 1 "ERROR: TouchControls: path is invalid."
check "prefix-only motor mismatch fails" 1 "ERROR: Chapter01RootOverlook: motor_reference_missing"

if [[ "$failures" -ne 0 ]]; then
	echo "checker classification self-test: ${failures} failed"
	exit 1
fi
echo "checker classification self-test: all passed"
