#!/usr/bin/env bash
# Usage: gallery.sh BASELINE_GAME OUTPUT. The baseline must use the same capture harness.
set -euo pipefail
base=$(realpath "${1:?Winter 2 project directory}")
gallery=$(realpath -m "${2:?New destination directory}")
engine=${GODOT_BIN:-godot}
mkdir -p "$gallery"
cap() {
    local name=$1 mode=$2 depth=$3 tier=$4 route=$5 short=$6 pitch=$7 project=$8
    mkdir -p "$gallery/$name"
    env SNOW_VIEWS=1 SNOW_PATH="$route" SNOW_SHORT="$short" WINTER3_PITCH="$pitch" WINTER3_MODE="$mode" WINTER3_DEPTH="$depth" SNOW_QUALITY="$tier" OUT_DIR="$gallery/$name" "$engine" --path "$project" --resolution 540x810 --audio-driver Dummy --script res://tests/winter2_capture.gd > "$gallery/$name/godot.log" 2>&1
    test -s "$gallery/$name/metrics.json"
    if rg 'SCRIPT ERROR|SHADER ERROR|^ERROR:|failed=true' "$gallery/$name/godot.log" | rg -v 'resources still in use at exit'; then return 1; fi
}
cap W2 base 55 HIGH donut 1 '' "$base"
cap A55 A 55 HIGH donut 1 40 game
cap B55 B 55 HIGH donut 1 40 game
cap C55 C 55 HIGH donut 1 40 game
cap C95 C 95 HIGH donut 0 40 game
cap C80 C 80 HIGH donut 1 40 game
cap C120 C 120 HIGH donut 1 40 game
cap C80pitch C 95 HIGH donut 1 80 game
cap C125pitch C 95 HIGH donut 1 125 game
for path in straight curve eight; do cap "$path" C 95 HIGH "$path" 1 40 game; done
for tier in LOW MEDIUM ULTRA AUTO; do cap "$tier" C 95 "$tier" donut 1 '' game; done
