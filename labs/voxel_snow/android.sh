#!/usr/bin/env bash
# Build one playable ARM64 LAB, then exercise that exact file in a fresh AVD.
set -euo pipefail
root="${RUNNER_TEMP:?}/voxel-snow"
pkg=com.karllondor.nitrowheelz.lab.voxelsnow
apk="$root/Nitro-Voxel-Snow-LAB-arm64.apk"
evidence="$root/evidence"

build() {
    mkdir -p "$evidence" "$root/xdata/godot/export_templates/4.7.2.stable" "$root/xconfig/godot"
    local base=https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable
    curl -fsSL --retry 3 "${base}_linux.x86_64.zip" -o "$root/editor.zip"
    curl -fsSL --retry 3 "${base}_export_templates.tpz" -o "$root/templates.tpz"
    (cd "$root" && sha256sum -c <<'SUMS'
cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4  editor.zip
f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011  templates.tpz
SUMS
    )
    unzip -qo "$root/editor.zip" -d "$root"
    unzip -jq "$root/templates.tpz" templates/android_release.apk templates/android_debug.apk -d "$root/xdata/godot/export_templates/4.7.2.stable"
    export XDG_DATA_HOME="$root/xdata" XDG_CONFIG_HOME="$root/xconfig"
    cat > "$root/xconfig/godot/editor_settings-4.7.tres" <<SETTINGS
[gd_resource type="EditorSettings" format=3]
[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME"
SETTINGS
    export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$root/voxel-lab.jks"
    export GODOT_ANDROID_KEYSTORE_RELEASE_USER=lab GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
    keytool -genkeypair -keystore "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" -storepass android \
        -keypass android -alias lab -dname 'CN=Voxel Snow Laboratory' -keyalg RSA -keysize 2048 -validity 3650 -noprompt
    python3 labs/voxel_snow/stage.py "$root/project"
    local engine="$root/Godot_v4.7.2-stable_linux.x86_64"
    "$engine" --headless --path "$root/project" --editor --import > "$root/import.log"
    "$engine" --headless --path "$root/project" --export-release 'Android LAB' "$apk" > "$root/export.log"
    local signer
    signer=$(find "$ANDROID_HOME/build-tools" -name apksigner | sort -V | tail -1)
    "$signer" verify --verbose --print-certs "$apk" > "$evidence/signature.txt"
    (cd "$root" && sha256sum Nitro-Voxel-Snow-LAB-arm64.apk) > "$evidence/apk.sha256"
}

await_event() {
    local marker=$1 deadline=$((SECONDS + $2))
    until adb logcat -d -v raw -s godot > "$root/logcat.txt" && grep -q "^$marker " "$root/logcat.txt"; do
        if (( SECONDS >= deadline )); then
            adb logcat -d -s godot AndroidRuntime DEBUG | tail -120
            adb shell dumpsys window | grep -E "mCurrentFocus|mFocusedApp" || true
            adb exec-out screencap -p > "$evidence/timeout-screen.png" || true
            return 1
        fi
        sleep 2
    done
    sed -n "s/^$marker //p" "$root/logcat.txt" | tail -1 | tr -d '\r' > "$evidence/$marker.json"
    echo "$marker $(cat "$evidence/$marker.json")"
}

touch_target() {
    local marker=$1 hold=$2 x y
    await_event "$marker" 120
    read -r x y < <(python3 - "$evidence/$marker.json" "$width" "$height" <<'PYCOORD'
import json, sys
u, v = json.load(open(sys.argv[1]))
assert 0 < u < 1 and 0 < v < 1, (u, v)
print(round(u * int(sys.argv[2])), round(v * int(sys.argv[3])))
PYCOORD
    )
    if (( hold > 0 )); then
        adb shell input touchscreen swipe "$x" "$y" "$x" "$y" "$hold"
    else
        adb shell input touchscreen tap "$x" "$y"
    fi
}

run() {
    test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
    for prop in ro.build.version.sdk ro.product.cpu.abilist ro.dalvik.vm.native.bridge; do
        echo "$prop=$(adb shell getprop "$prop")"
    done | tee "$evidence/guest.txt"
    local width=480 height=854
    adb shell wm size "${width}x${height}"
    adb shell wm density 240
    adb shell svc power stayon true
    adb shell settings put system screen_off_timeout 1800000
    adb shell settings put secure immersive_mode_confirmations confirmed
    adb install --abi arm64-v8a "$apk" | tee "$evidence/install.txt"
    adb logcat -c
    adb shell monkey -p "$pkg" 1 >/dev/null
    await_event SNOW_READY 180
    touch_target SNOW_GAS_UV 4200
    await_event SNOW_DRIVE 120
    adb shell dumpsys meminfo "$pkg" > "$evidence/drive-meminfo.txt"
    touch_target SNOW_QUICK_UV 0
    await_event SNOW_BENCH_START 120
    await_event SNOW_ANDROID_RESULT 1200
    adb shell dumpsys meminfo "$pkg" > "$evidence/meminfo.txt"
    grep -E "TOTAL PSS:|TOTAL RSS:" "$evidence/meminfo.txt" || true
    stat -c 'APK_BYTES %s' "$apk"
    cat "$evidence/apk.sha256"
    touch_target SNOW_SETTINGS_UV 0
    touch_target SNOW_CELL_UV 0
    await_event SNOW_OPTION_SIZE 90
    touch_target SNOW_METHOD_UV 0
    await_event SNOW_OPTION_METHOD 90
    touch_target SNOW_COLLISION_UV 0
    await_event SNOW_OPTION_COLLISION 90
    python3 - "$evidence" <<'PY'
import json, sys
from pathlib import Path
p = Path(sys.argv[1])
ready, drive, bench = [json.loads((p / (s + ".json")).read_text()) for s in
                       ("SNOW_READY", "SNOW_DRIVE", "SNOW_ANDROID_RESULT")]
assert ready["arch"] == "arm64" and ready["voxel"] == "VoxelBuffer" and ready["renderer"] == "gl_compatibility", ready
assert min(drive["wheels"]) > 4 and drive["mesh_updates"] > 0, drive
assert bench["frames"] == 480 and min(bench["wheels"]) > 0 and bench["rebuilds"] and bench["draw_p95_ms"] > 0, bench
choice = json.loads((p / "SNOW_OPTION_COLLISION.json").read_text())
assert choice == {"cell":0.04, "method":"wheel", "collision":True}, choice
print(json.dumps(bench))
PY
}
case "${1:-}" in
    build) build ;;
    run) run ;;
    *) exit 2 ;;
esac
