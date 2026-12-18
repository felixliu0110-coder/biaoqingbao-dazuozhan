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
# Runner subprocess tests: real subprocess execution of the checked runner
# with a fake godot, covering main/EXIT-trap lifecycle and exit-code passthrough.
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

# --- Runner main / EXIT trap subprocess tests ---
# Run the checked runner in a real subprocess (not source-only) with a fake
# `godot` on PATH and a temp dir; no real Godot installation is required.

runner_tmp=""
runner_cleanup() {
	if [[ -n "$runner_tmp" && -d "$runner_tmp" ]]; then
		rm -rf "$runner_tmp"
	fi
}

write_fake_godot() {
	local behavior="$1"
	local bin_dir="$runner_tmp/bin"
	mkdir -p "$bin_dir"
	case "$behavior" in
		exit0_empty)
			cat > "$bin_dir/godot" <<'FAKE'
#!/bin/bash
exit 0
FAKE
			;;
		exit3)
			cat > "$bin_dir/godot" <<'FAKE'
#!/bin/bash
exit 3
FAKE
			;;
		unknown_error)
			cat > "$bin_dir/godot" <<'FAKE'
#!/bin/bash
echo "ERROR: Some other unexpected runtime failure."
exit 0
FAKE
			;;
	esac
	chmod +x "$bin_dir/godot"
}

runner_case() {
	local name="$1" expected="$2" behavior="$3" mode="${4:-args}"
	runner_tmp="$(mktemp -d)"
	mkdir -p "$runner_tmp/tmp"
	write_fake_godot "$behavior"
	local runner_bin="$runner_tmp/bin"
	local runner_out=""
	local runner_status=0
	if [[ "$mode" == "argless" ]]; then
		runner_out="$(TMPDIR="$runner_tmp/tmp" PATH="$runner_bin:$PATH" bash "$SCRIPT_DIR/run-godot-checked.sh" 2>&1)" || runner_status=$?
	else
		runner_out="$(TMPDIR="$runner_tmp/tmp" PATH="$runner_bin:$PATH" bash "$SCRIPT_DIR/run-godot-checked.sh" --editor --quit 2>&1)" || runner_status=$?
	fi
	local ok=1
	if [[ "$runner_status" != "$expected" ]]; then
		ok=0
		echo "FAIL: $name (expected ${expected}, got ${runner_status})"
		echo "  output: $runner_out"
	fi
	# The runner-created log file must be removed by its EXIT cleanup. The
	# private TMPDIR must hold no leftover file after the subprocess exits.
	if [[ "$mode" != "argless" ]] && [[ -n "$(find "$runner_tmp/tmp" -type f 2>/dev/null)" ]]; then
		ok=0
		echo "FAIL: $name (runner log file was not cleaned up; leftover in TMPDIR)"
		find "$runner_tmp/tmp" -type f 2>/dev/null | sed 's/^/  leftover: /'
	fi
	if [[ "$mode" == "argless" && "$runner_out" == *"unbound variable"* ]]; then
		ok=0
		echo "FAIL: $name (unbound variable leaked on argless early exit)"
	fi
	if [[ "$ok" -eq 1 ]]; then
		echo "PASS: $name"
	else
		failures=$((failures + 1))
	fi
	runner_cleanup
}

runner_case "subprocess clean fake godot exits 0 and traps clean up" 0 exit0_empty
runner_case "subprocess nonzero fake godot preserves exit code 3" 3 exit3
runner_case "subprocess unknown ERROR is rejected by classifier" 1 unknown_error
runner_case "subprocess argless early exit is 2 without unbound variable" 2 exit0_empty argless

if [[ "$failures" -ne 0 ]]; then
	echo "checker classification self-test: ${failures} failed"
	exit 1
fi
echo "checker classification self-test: all passed"
