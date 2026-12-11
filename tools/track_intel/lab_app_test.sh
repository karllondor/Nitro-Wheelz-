#!/usr/bin/env bash
# NITRO TRACK INTELLIGENCE LAB APP: stage the exact LAB project the APK is built from and run
# game/tests/track_intel/nti_lab_app_test.gd on it under a real (xvfb) display: hub, BACK, selectors,
# label fit, layer explanations, synthetic touch (tap / pan / pinch), Owner QA screenshots.
#   GODOT_BIN=/path/to/Godot tools/track_intel/lab_app_test.sh /abs/out/dir
set -uo pipefail
cd "$(dirname "$0")/../.."
GODOT_BIN="${GODOT_BIN:-godot}"
OUT="${1:?usage: lab_app_test.sh /abs/out/dir}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
STAGE_ONLY=1 bash tools/track_intel/build_lab_apk.sh "$OUT/work" || exit 1
STAGE="$OUT/work/stage"
PROFILE="$(mktemp -d)"
trap 'rm -rf "$PROFILE"' EXIT
XDG_DATA_HOME="$PROFILE" "$GODOT_BIN" --headless --editor --path "$STAGE" --import > "$OUT/import.log" 2>&1 || true
XDG_DATA_HOME="$PROFILE" xvfb-run -a -s "-screen 0 2000x2600x24" "$GODOT_BIN" --path "$STAGE" --resolution 1080x2400 \
    --audio-driver Dummy --script res://tests/track_intel/nti_lab_app_test.gd -- --out "$OUT" 2>&1 | tee "$OUT/lab_app_test.log" | grep -E "^(PASS|FAIL|CHECK FAILED|SCRIPT ERROR|shot|portrait|ERROR: (Failed|Parse))" 
grep -q "^PASS:" "$OUT/lab_app_test.log"
