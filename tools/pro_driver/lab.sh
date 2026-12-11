#!/usr/bin/env bash
# NITRO PRO DRIVER LAB (#157): open the LAB entry in an ISOLATED user-data profile (Linux).
# The player's saves, records, stars, unlocks, garage choice and replay library are never used:
# Godot's user:// is redirected with XDG_DATA_HOME to a separate folder that carries the LAB
# marker file the LAB requires. Not linked from any production menu.
#   GODOT_BIN=/path/to/Godot tools/pro_driver/lab.sh [LAB_PROFILE_DIR]
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT_BIN="${GODOT_BIN:-godot}"
PROFILE="${1:-${HOME}/.local/share/nitro_pro_driver_lab}"
USER_DIR="$PROFILE/godot/app_userdata/Nitro Wheelz"
mkdir -p "$USER_DIR"
echo "isolated LAB profile for NITRO PRO DRIVER (#157)" > "$USER_DIR/NITRO_PRO_DRIVER_LAB_PROFILE"
echo "LAB profile: $USER_DIR"
exec env XDG_DATA_HOME="$PROFILE" "$GODOT_BIN" --path game res://scenes/labs/pro_driver_lab.tscn
