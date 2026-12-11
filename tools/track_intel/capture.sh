#!/usr/bin/env bash
# NITRO TRACK INTELLIGENCE 1.0 · Phase A (#158): render the Gate A review screenshots (top-down,
# real track nodes + read-only zone overlay) with a virtual display. Needs xvfb-run.
#   GODOT_BIN=/path/to/Godot tools/track_intel/capture.sh /abs/out/dir [shot1,shot2,...]
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT_BIN="${GODOT_BIN:-godot}"
OUT="${1:?usage: capture.sh /abs/out/dir [shots]}"
ONLY=()
if [ -n "${2:-}" ]; then ONLY=(--only "$2"); fi
SIZE="${NTI_CAPTURE_SIZE:-1600}"
PROFILE="$(mktemp -d)"
trap 'rm -rf "$PROFILE"' EXIT
XDG_DATA_HOME="$PROFILE" xvfb-run -a -s "-screen 0 ${SIZE}x${SIZE}x24" "$GODOT_BIN" --path game \
    --resolution "${SIZE}x${SIZE}" --audio-driver Dummy --script res://tests/track_intel/nti_capture.gd \
    -- --out "$OUT" --hide-ui 1 "${ONLY[@]}"
