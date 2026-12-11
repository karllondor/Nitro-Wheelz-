#!/usr/bin/env bash
# NITRO PRO DRIVER LAB (#157): run the LAB's own tests in a fresh ISOLATED user-data profile.
#   GODOT_BIN=/path/to/Godot tools/pro_driver/run_tests.sh
# Prints one PASS/FAIL line per test. A process still alive 20 s after its PASS line is killed and
# reported as a WARNING (the known headless engine shutdown hang, see tools/run_godot_checks.sh).
set -uo pipefail
cd "$(dirname "$0")/../.."
GODOT_BIN="${GODOT_BIN:-godot}"
PROFILE="$(mktemp -d)"
trap 'rm -rf "$PROFILE"' EXIT
USER_DIR="$PROFILE/godot/app_userdata/Nitro Wheelz"
mkdir -p "$USER_DIR"
echo "isolated LAB profile for NITRO PRO DRIVER (#157) tests" > "$USER_DIR/NITRO_PRO_DRIVER_LAB_PROFILE"
status=0
for spec in pd_lifecycle_test pd_lab_test; do
    log="$PROFILE/$spec.log"
    XDG_DATA_HOME="$PROFILE" "$GODOT_BIN" --headless --audio-driver Dummy --path game --fixed-fps 120 \
        --script "res://tests/pro_driver/$spec.gd" > "$log" 2>&1 &
    pid=$! start=$SECONDS passed_at=-1
    while kill -0 "$pid" 2>/dev/null; do
        if [ "$passed_at" -lt 0 ] && grep -q '^PASS:' "$log"; then passed_at=$SECONDS; fi
        if [ "$passed_at" -ge 0 ] && [ $((SECONDS - passed_at)) -ge 20 ]; then
            kill -9 "$pid" 2>/dev/null; echo "WARNING: $spec shutdown hang after PASS (killed)"; break
        fi
        if [ $((SECONDS - start)) -ge 600 ]; then kill -9 "$pid" 2>/dev/null; echo "FAIL: $spec timeout"; break; fi
        sleep 1
    done
    wait "$pid" 2>/dev/null
    grep -E '^\s+(ok|BAD) ' "$log"
    if grep -Eq 'SCRIPT ERROR|ERROR:|^FAIL' "$log" || ! grep -q '^PASS:' "$log"; then
        grep -E 'SCRIPT ERROR|ERROR:|FAIL' "$log" | head -20
        echo "FAIL: $spec"; status=1
    else
        echo "PASS: $spec"
    fi
done
exit $status
