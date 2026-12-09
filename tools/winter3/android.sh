#!/usr/bin/env bash
set -euo pipefail
stage="${RUNNER_TEMP:?}/winter3-tools"
base=https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable
mkdir -p "$stage" builds/android
curl -fsSL --retry 3 "${base}_linux.x86_64.zip" -o "$stage/editor.zip"
curl -fsSL --retry 3 "${base}_export_templates.tpz" -o "$stage/templates.tpz"
(cd "$stage" && sha256sum --check <<'SUMS'
cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4  editor.zip
f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011  templates.tpz
SUMS
)
export XDG_DATA_HOME="$stage/data" XDG_CONFIG_HOME="$stage/config"
templates="$XDG_DATA_HOME/godot/export_templates/4.7.2.stable"
mkdir -p "$templates" "$XDG_CONFIG_HOME/godot"
unzip -jq "$stage/templates.tpz" templates/android_debug.apk -d "$templates"
unzip -qo "$stage/editor.zip" -d "$stage"
cat > "$XDG_CONFIG_HOME/godot/editor_settings-4.7.tres" <<SETTINGS
[gd_resource type="EditorSettings" format=3]
[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME"
SETTINGS
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$stage/lab.jks"
export GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
keytool -genkeypair -keystore "$GODOT_ANDROID_KEYSTORE_DEBUG_PATH" -storepass android -keypass android \
    -alias androiddebugkey -dname 'CN=Nitro Winter 3 LAB' -keyalg RSA -keysize 2048 -validity 3650 -noprompt
engine="$stage/Godot_v4.7.2-stable_linux.x86_64"
if [[ "${1:-}" == "--renderer-ab" ]]; then
    GODOT_BIN="$engine" python3 tools/winter3/renderer_ab.py builds/android
    exit 0
fi
# Use an isolated copy so the two protected release presets remain canonical.
cp -a game "$stage/project"
cat tools/winter3/arm64-preset.cfg >> "$stage/project/export_presets.cfg"
"$engine" --headless --path "$stage/project" --editor --import
apk="$PWD/builds/android/Nitro-Winter-3-LAB-arm64.apk"
"$engine" --headless --path "$stage/project" --export-debug 'Winter 3 Android ARM64 LAB' "$apk"
signer=$(find "$ANDROID_HOME/build-tools" -name apksigner | sort -V | tail -1)
"$signer" verify --verbose "$apk" > builds/signature.txt
sha256sum "$apk" > builds/apk-sha256.txt
