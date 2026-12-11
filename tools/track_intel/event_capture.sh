#!/usr/bin/env bash
# NITRO TRACK INTELLIGENCE 1.0 · Phase B (#159): render the Gate B review screenshots of the DRIFT LINE
# DEBUG VIEW (real track nodes in Practice / Club / Pro, both directions, real event paint, read-only
# overlays, legend, validator; landscape 1920x1080 and phone portrait 1080x1920). Needs xvfb-run.
#   GODOT_BIN=/path/to/Godot tools/track_intel/event_capture.sh /abs/out/dir [shot1,shot2,...]
# Optional NTI_BUILDER_SAVE=/abs/nitro_track_terrain_drive.json: a track saved by the Terrain Builder,
# copied into the throw-away capture profile so the LAB previews it read-only (shots 33/34).
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT_BIN="${GODOT_BIN:-godot}"
OUT="${1:?usage: event_capture.sh /abs/out/dir [shots]}"
ONLY=()
if [ -n "${2:-}" ]; then ONLY=(--only "$2"); fi
PROFILE="$(mktemp -d)"
trap 'rm -rf "$PROFILE"' EXIT
if [ -n "${NTI_BUILDER_SAVE:-}" ]; then
    mkdir -p "$PROFILE/godot/app_userdata/Nitro Wheelz"
    cp "$NTI_BUILDER_SAVE" "$PROFILE/godot/app_userdata/Nitro Wheelz/nitro_track_terrain_drive.json"
fi
XDG_DATA_HOME="$PROFILE" xvfb-run -a -s "-screen 0 1920x1920x24" "$GODOT_BIN" --path game \
    --resolution 1920x1080 --audio-driver Dummy --script res://tests/track_intel/nti_event_capture.gd \
    -- --out "$OUT" "${ONLY[@]}"
