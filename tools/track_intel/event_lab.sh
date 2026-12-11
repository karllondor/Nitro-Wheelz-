#!/usr/bin/env bash
# NITRO TRACK INTELLIGENCE 1.0 · Phase B (#159): open the READ-ONLY DRIFT LINE DEBUG VIEW
# (Event Intelligence LAB) on Linux / desktop. It writes nothing. By default user:// is redirected to a
# separate folder; set NTI_LAB_PROFILE to your game profile folder to preview your own saved Builder /
# Node Editor track (MY TERRAIN BUILDER TRACK / MY NODE EDITOR TRACK entries; read-only).
#   GODOT_BIN=/path/to/Godot tools/track_intel/event_lab.sh [--track workshop|fuji|touge|tiles|sweepers|...]
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT_BIN="${GODOT_BIN:-godot}"
PROFILE="${NTI_LAB_PROFILE:-${HOME}/.local/share/nitro_track_zones_lab}"
mkdir -p "$PROFILE"
exec env XDG_DATA_HOME="$PROFILE" "$GODOT_BIN" --path game res://scenes/labs/event_intel_lab.tscn -- "$@"
