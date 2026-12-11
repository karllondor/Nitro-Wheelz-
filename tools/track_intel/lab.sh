#!/usr/bin/env bash
# NITRO TRACK INTELLIGENCE 1.0 · Phase A (#158): open the READ-ONLY TRACK ZONES LAB (Linux/desktop).
# It writes nothing; user:// is still redirected to a separate folder so no player profile is read.
#   GODOT_BIN=/path/to/Godot tools/track_intel/lab.sh [--track sweepers|shin_kawa|park_route|cargo|...]
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT_BIN="${GODOT_BIN:-godot}"
PROFILE="${NTI_LAB_PROFILE:-${HOME}/.local/share/nitro_track_zones_lab}"
mkdir -p "$PROFILE"
exec env XDG_DATA_HOME="$PROFILE" "$GODOT_BIN" --path game res://scenes/labs/track_zones_lab.tscn -- "$@"
