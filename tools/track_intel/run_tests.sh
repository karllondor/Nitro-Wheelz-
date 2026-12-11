#!/usr/bin/env bash
# NITRO TRACK INTELLIGENCE 1.0 · Phase A (#158) + Phase B (#159): the geometry-contract / TRACK ZONES
# test and the Event Intelligence / Event Validator / legacy parity test, each in a fresh ISOLATED
# user-data profile, plus the scope check (NTI adds files only; Phase A unchanged since Gate A).
#   GODOT_BIN=/path/to/Godot tools/track_intel/run_tests.sh
# Optional: NTI_EXPORT=/abs/dir writes the map data (*.nti.json) and report.json there (Phase A);
# NTI_EXPORT_B=/abs/dir writes the Phase B report.json; NTI_ONLY="nti_event_test" runs one test;
# NTI_CHECK_LOG=/abs/file keeps the per-check "ok" / "CHECK FAILED" lines.
# The tests compare against game/tests/track_intel/golden_phase_a.json / golden_phase_b.json; they never
# rewrite them (regenerating needs NTI_WRITE_GOLDEN / NTI_WRITE_GOLDEN_B and an owner-reviewed reason).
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
for spec in ${NTI_ONLY:-nti_contract_test nti_event_test}; do
    log="$PROFILE/$spec.log"
    mkdir -p "$PROFILE/user-$spec"
    XDG_DATA_HOME="$PROFILE/user-$spec" "$GODOT_BIN" --headless --audio-driver Dummy --path game \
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
    if [ -n "${NTI_CHECK_LOG:-}" ]; then grep -E '^  ok |CHECK FAILED|^NTI checks|^NTI Phase B|^PASS:' "$log" > "${NTI_CHECK_LOG%.txt}_$spec.txt"; fi
    grep -E '^NTI checks|^NTI Phase B|^EXPORT' "$log"
    if grep -Eq 'SCRIPT ERROR|ERROR:|^FAIL|CHECK FAILED' "$log" || ! grep -q '^PASS:' "$log"; then
        grep -E 'SCRIPT ERROR|ERROR:|FAIL' "$log" | head -40
        echo "FAIL: $spec"; status=1
    else
        echo "PASS: $spec"
    fi
done
exit $status
