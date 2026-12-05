#!/usr/bin/env bash
# Disposable CI emulator only. The APKs and signing key stay under RUNNER_TEMP.
set -euo pipefail
root="${RUNNER_TEMP:?}/tatra-android"
evidence="$root/evidence"
mkdir -p "$evidence"

build() {
    sudo chmod 666 /dev/kvm
    local base=https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable
    curl -fsSL --retry 3 "${base}_linux.x86_64.zip" -o "$root/editor.zip"
    curl -fsSL --retry 3 "${base}_export_templates.tpz" -o "$root/templates.tpz"
    (cd "$root" && sha256sum -c <<'HASHES'
cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4  editor.zip
f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011  templates.tpz
HASHES
    )
    unzip -q "$root/editor.zip" -d "$root"
    local engine="$root/Godot_v4.7.2-stable_linux.x86_64"
    local templates="$HOME/.local/share/godot/export_templates/4.7.2.stable"
    mkdir -p "$templates" "$HOME/.config/godot"
    unzip -jq "$root/templates.tpz" 'templates/android_release.apk' 'templates/android_debug.apk' -d "$templates"
    cat > "$HOME/.config/godot/editor_settings-4.7.tres" <<EOF
[gd_resource type="EditorSettings" format=3]
[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME"
EOF
    local signer
    signer=$(find "$ANDROID_HOME/build-tools" -name apksigner | sort -V | tail -1)
    keytool -genkeypair -keystore "$root/emulator.jks" -storepass android -keypass android \
        -alias emulator -dname 'CN=Disposable emulator' -keyalg RSA -keysize 2048 -validity 2 -noprompt
    local lane stage mode project
    for lane in original native; do
        stage=--original-only
        mode=--original
        if [[ "$lane" == native ]]; then stage=--qualify; mode=--terrain3d; fi
        project="$root/$lane"
        python3 labs/tatra_terrain3d/stage.py "$project" "$stage"
        sed -i "/^\[preset.1.options\]/a command_line/extra_args=\"-- $mode --benchmark\"" "$project/export_presets.cfg"
        "$engine" --headless --path "$project" --editor --import > "$root/$lane-import.log"
        "$engine" --headless --path "$project" --export-release 'Android Debug' "$root/$lane.apk" > "$root/$lane-export.log"
        "$signer" sign --ks "$root/emulator.jks" --ks-pass pass:android "$root/$lane.apk"
    done
}

trial() {
    local lane=$1 pkg=com.karllondor.nitrowheelz
    adb install --abi arm64-v8a "$root/$lane.apk" | tee "$evidence/$lane-install.txt"
    adb logcat -c
    adb shell monkey -p "$pkg" 1 >/dev/null
    local started=$SECONDS
    until adb logcat -v raw -d -s godot > "$root/$lane.log" && grep -q '^TATRA_END' "$root/$lane.log"; do
        # dumpsys reports app PSS in KiB. Keep samples separate from desktop RSS.
        adb shell dumpsys meminfo "$pkg" | awk '/TOTAL PSS:/ {print $3}' >> "$evidence/$lane-pss-kib.txt"
        if (( SECONDS - started > 480 )); then
            adb logcat -d -s godot AndroidRuntime DEBUG | tail -120
            return 1
        fi
        sleep 5
    done
    sed -n 's/^TATRA_PART //p' "$root/$lane.log" | tr -d '\r\n' > "$evidence/$lane.txt"
    echo >> "$evidence/$lane.txt"
    cat "$evidence/$lane.txt"
    awk 'NF {if ($1 > peak) peak=$1} END {if (peak) print "Sampled peak PSS KiB:", peak}' "$evidence/$lane-pss-kib.txt"
    adb uninstall "$pkg"
}

run_trials() {
    [[ "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" == 1 ]]
    local pkg=com.karllondor.nitrowheelz
    if adb shell pm path "$pkg" | grep -q 'package:'; then
        echo "Expected a clean emulator without an installed game" >&2
        return 1
    fi
    for prop in ro.build.version.sdk ro.product.cpu.abilist ro.dalvik.vm.native.bridge; do
        echo "$prop=$(adb shell getprop "$prop")"
    done | tee "$evidence/guest.txt"
    adb shell wm size 480x854
    adb shell wm density 160
    trial original
    trial native
    python3 - "$evidence" <<'PY'
import json, sys
from pathlib import Path
pair = []
for lane in ("original", "native"):
    data = json.loads((Path(sys.argv[1]) / (lane + ".txt")).read_text())
    assert data["variant"] == lane and data["arch"] == "arm64" and not data["failures"], data
    pair.append(data)
for key in ("fixture_sha256", "poses_sha256", "camera_transform", "car", "camera", "time",
            "quality", "viewport", "scale", "msaa", "method", "warmup", "samples"):
    assert pair[0][key] == pair[1][key], key
PY
}

case "${1:-}" in
    build) build ;;
    run) run_trials ;;
    *) echo "Use build or run" >&2; exit 2 ;;
esac
