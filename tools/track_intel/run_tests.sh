#!/usr/bin/env bash
# NITRO TRACK INTELLIGENCE 1.0 · Phase A (#158): the geometry-contract / TRACK ZONES tests in a fresh
# ISOLATED user-data profile, plus the scope check (Phase A adds files only).
#   GODOT_BIN=/path/to/Godot tools/track_intel/run_tests.sh
# Optional: NTI_EXPORT=/abs/dir writes the map data (*.nti.json) and report.json there;
# NTI_CHECK_LOG=/abs/file keeps the per-check "ok" / "CHECK FAILED" lines.
# The test compares against game/tests/track_intel/golden_phase_a.json; it never rewrites it
# (regenerating needs an explicit NTI_WRITE_GOLDEN=/abs/file and an owner-reviewed reason).
set -uo pipefail
cd "$(dirname "$0")/../.."
GODOT_BIN="${GODOT_BIN:-godot}"
if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
    echo "BLOCKED: Godot missing; set GODOT_BIN=/path/to/Godot" >&2
    exit 2
fi
EXPECTED_BASE="$(sed 's/-stable/.stable/' .godot-version)"
ACTUAL="$("$GODOT_BIN" --version)"
case "$ACTUAL" in
    "$EXPECTED_BASE"*) echo "PINNED: $ACTUAL";;
    *) echo "FAIL: need $(cat .godot-version) but found $ACTUAL" >&2; exit 3;;
esac
PROFILE="$(mktemp -d)"
trap 'rm -rf "$PROFILE"' EXIT
status=0
bash tools/track_intel/scope_check.sh || status=1
XDG_DATA_HOME="$PROFILE" "$GODOT_BIN" --headless --audio-driver Dummy --path game --import > "$PROFILE/import.log" 2>&1
for spec in nti_contract_test; do
    log="$PROFILE/$spec.log"
    XDG_DATA_HOME="$PROFILE" "$GODOT_BIN" --headless --audio-driver Dummy --path game \
        --script "res://tests/track_intel/$spec.gd" > "$log" 2>&1 &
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
    if [ -n "${NTI_CHECK_LOG:-}" ]; then grep -E '^  ok |CHECK FAILED|^NTI checks|^PASS:' "$log" > "$NTI_CHECK_LOG"; fi
    grep -E '^NTI checks|^EXPORT' "$log"
    if grep -Eq 'SCRIPT ERROR|ERROR:|^FAIL|CHECK FAILED' "$log" || ! grep -q '^PASS:' "$log"; then
        grep -E 'SCRIPT ERROR|ERROR:|FAIL' "$log" | head -40
        echo "FAIL: $spec"; status=1
    else
        echo "PASS: $spec"
    fi
done
exit $status
