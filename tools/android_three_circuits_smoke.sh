#!/usr/bin/env bash
set -euo pipefail

apk=$(find builds/android -name '*.apk' -print -quit)
pkg="${NITRO_PKG:?Set NITRO_PKG to the debug review package}"
upgrade_only=false
case "${NITRO_SMOKE:-circuits}" in
    hotfix)
        case_name=hotfix
        shots=(paint-0 chase-paint-0 paint-1 chase-paint-1 paint-2 chase-paint-2 paint-3 chase-paint-3
            results-pro retry-five retry-paint results-club results-practice results-ordinary)
        ;;
    tracks)
        case_name=tracks
        shots=()
        ;;
    uxrescue)
        # issue #65 / #59: real adb swipe + Android BACK on the menus, cards and garage (android_ux_checks.gd)
        case_name=uxrescue
        shots=(ux-dev-top ux-dev-scrolled ux-main-back ux-gesture ux-delete ux-rename ux-garage ux-race-hud)
        ;;
    upgrade)
        case_name=uxrescue
        upgrade_only=true
        shots=()
        : "${NITRO_PREV_DIR:?A signed baseline APK is required for upgrade verification}"
        ;;
    circuits)
        case_name=circuits
        shots=()
        for circuit in driftwood_circuit testandori_raceway fuji_speedway_short; do
            shots+=("$circuit-editor" "$circuit-race")
        done
        ;;
    *)
        echo "Unknown Android review smoke case" >&2
        exit 2
        ;;
esac
out="builds/$case_name-android"
verdict="$case_name-verdict.txt"
mkdir -p "$out"
# The preceding signed review may age out of Actions retention. When present,
# exercise a real Android upgrade and verify that app-private data survives.
previous=""
upgrade_dir="$out/upgrade-fixtures"
upgrade_files=(nitro_track_qa_upgrade.json nitro_local_runs.json)
if [[ "$case_name" == uxrescue && -n "${NITRO_PREV_DIR:-}" ]]; then
    source tools/channels.env
    current_sha=$(cut -d ' ' -f1 "$apk.sha256")
    printf '%s  %s\n' "$current_sha" "$apk" | sha256sum -c -
    upgrade_files+=(nitro_driver.cfg nitro_garage.cfg nitro_settings.cfg nitro_park.cfg)
fi

verify_installed_version() {
    local expected_name="$1" expected_code="$2" package_info installed_name
    package_info=$(adb shell dumpsys package "$pkg")
    installed_name=$(awk -F= '/^[[:space:]]*versionName=/{print $2;exit}' <<< "$package_info")
    if [[ "$installed_name" != "$expected_name" ]] || ! grep -Eq "^[[:space:]]*versionCode=$expected_code([[:space:]]|$)" <<< "$package_info"; then
        echo "FAIL: $pkg did not install as versionName $expected_name and versionCode $expected_code" >&2
        return 1
    fi
    echo "PASS: installed $pkg versionName $expected_name versionCode $expected_code"
}
compare_save_fixtures() {
    local phase="$1" file snapshot_dir="$out/saves-$1"
    mkdir -p "$snapshot_dir"
    for file in "${upgrade_files[@]}"; do
        if ! adb shell -T run-as "$pkg" cat "files/$file" > "$snapshot_dir/$file"; then
            echo "FAIL: unable to read $file $phase" >&2
            return 1
        fi
        if ! cmp "$upgrade_dir/$file" "$snapshot_dir/$file"; then
            sha256sum "$upgrade_dir/$file" "$snapshot_dir/$file" >&2
            echo "FAIL: $file changed $phase" >&2
            return 1
        fi
        echo "PASS: $file byte-identical $phase"
    done
}

if [[ "$case_name" == hotfix || "$case_name" == tracks || "$case_name" == uxrescue ]]; then
    previous_dir=builds/android-pr45
    previous_version=v0.1.49
    previous_sha=6fc57b954555c048c5f909a43cf2c7e53c29b7ea993bd2209dfe708b50e3b761
    target_version=v0.1.50
    if [[ "$case_name" == tracks ]]; then
        previous_dir=builds/android-pr58
        previous_version=v0.1.50
        previous_sha=02073a39db1d86c44d0ae382d0a35a0580b3b132134dee1a1eee269dc8278515
        target_version=v0.1.51
    fi
    if [[ "$case_name" == uxrescue ]]; then
        # Two-channel CI (issue #68): the workflow passes the last delivered QA APK from tools/channels.env.
        if [[ -n "${NITRO_PREV_DIR:-}" ]]; then
            previous_dir="$NITRO_PREV_DIR"
            previous_version="${NITRO_PREV_VERSION:?}"
            previous_sha="${NITRO_PREV_SHA:?}"
        elif [[ -d builds/android-qa0153 ]]; then
            previous_dir=builds/android-qa0153
            previous_version=v0.1.53
            previous_sha=09babebae6b8f1bce31ef39ff9074dc73d0ee9b149a682f8febf1c6e10752535
        else
            previous_dir=builds/android-pr63
            previous_version=v0.1.51
            previous_sha=b5cea4df5d84095f312504d0a0352f8adb34ea9e64a4c1751f38a5c1a1e68003
        fi
        target_version=v$(cat VERSION)
    fi
    if [[ -d "$previous_dir" ]]; then
        previous=$(find "$previous_dir" -name '*.apk' -print -quit)
    fi
    if [[ -n "$previous" ]]; then
        printf '%s  %s\n' "$previous_sha" "$previous" | sha256sum -c -
        adb install -r "$previous"
        if [[ "$case_name" == uxrescue && -n "${NITRO_PREV_DIR:-}" ]]; then
            verify_installed_version "${previous_version#v}" "$QA_LAST_VERSION_CODE"
        fi
        adb shell run-as "$pkg" mkdir -p files
        mkdir -p "$upgrade_dir"
        cp game/tracks/fuji_speedway_short.json "$upgrade_dir/nitro_track_qa_upgrade.json"
        printf '%s\n' '[{"track_id":"driftwood_circuit","seconds":183.24,"score":9900,"stars":1,"driver":"QA","car":"e30"}]' > "$upgrade_dir/nitro_local_runs.json"
        if [[ "$case_name" == uxrescue && -n "${NITRO_PREV_DIR:-}" ]]; then
            printf '%s\n' '[player]' 'driver_name="Upgrade QA"' '[avatar]' 'skin=2' 'style=2' > "$upgrade_dir/nitro_driver.cfg"
            printf '%s\n' '[garage]' 'paint="blue"' '[cosmetics_blue]' 'paint_color_hex="#267A80"' 'paint_finish="metallic"' 'livery_id="stripes"' > "$upgrade_dir/nitro_garage.cfg"
            printf '%s\n' '[ui]' 'accent="pink"' '[audio]' 'sound_on=true' 'music=0.37' 'mix_rev=1' > "$upgrade_dir/nitro_settings.cfg"
            printf '%s\n' '[tutorial]' 'completed=PackedStringArray("gas", "steer")' 'seen=true' > "$upgrade_dir/nitro_park.cfg"
        fi
        for file in "${upgrade_files[@]}"; do
            adb shell -T "run-as $pkg sh -c 'cat > files/$file'" < "$upgrade_dir/$file"
        done
        compare_save_fixtures before-upgrade
    elif [[ "$case_name" == uxrescue && -n "${NITRO_PREV_DIR:-}" ]]; then
        echo "FAIL: required previous QA APK is missing from $previous_dir" >&2
        exit 1
    else
        echo "SKIP: the signed $previous_version artifact is unavailable" | tee "$out/upgrade-verdict.txt"
    fi
fi
# Gesture navigation (most current phones) is switched on BEFORE the game starts: switching it while the game runs is an
# overlay change that recreates the activity, which is not a BACK test.
if [[ "${NITRO_NAV:-buttons}" == gesture ]]; then
    adb shell cmd overlay enable com.android.internal.systemui.navbar.gestural || true
    sleep 3
fi
adb install -r "$apk"
if [[ "$case_name" == uxrescue && -n "${NITRO_PREV_DIR:-}" ]]; then
    verify_installed_version "${target_version#v}" "$(sed -n 's/^version\/code=//p' game/export_presets.cfg)"
    compare_save_fixtures after-install
fi
adb shell am force-stop "$pkg"
adb shell settings put secure immersive_mode_confirmations confirmed
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
if [[ "$case_name" == uxrescue ]]; then
    # The reviewed Developer categories fit without scrolling on taller portrait windows.
    adb shell wm size 720x1280
else
    adb shell wm size 720x1536
fi
adb shell wm density 240
adb shell run-as "$pkg" mkdir -p files
adb shell run-as "$pkg" rm -f "files/$verdict"
for shot in "${shots[@]}"; do
    adb shell run-as "$pkg" rm -f "files/ready-$shot" "files/captured-$shot"
done
if [[ "$upgrade_only" == false ]]; then
    adb shell run-as "$pkg" touch "files/qa-$case_name.once"
fi
adb shell monkey -p "$pkg" 1
trap 'adb logcat -d -s godot > "$out/godot.log" || true' EXIT

if [[ "$upgrade_only" == true ]]; then
    # Launch normally and independently verify an actual rendered Home screen.
    # This path does not require debug test markers inside the released APK.
    for attempt in {1..45}; do
        adb exec-out screencap -p > "$out/normal-home.png"
        home_text=$(tesseract "$out/normal-home.png" stdout --psm 11 2>/dev/null)
        if grep -Eiq 'DRIFT[[:space:]]+PARK' <<< "$home_text" && grep -Eiq 'GARAGE' <<< "$home_text" \
            && grep -Eiq 'TRACK[[:space:]]+BUILDER' <<< "$home_text"; then
            break
        fi
        if [[ "$attempt" == 45 ]]; then
            echo "FAIL: the upgraded APK did not render the Home menu" >&2
            exit 1
        fi
        sleep 2
    done
    adb shell pidof "$pkg"
    compare_save_fixtures after-normal-launch | tee "$out/upgrade-verdict.txt"
    echo "PASS: signed $previous_version to $target_version in-place upgrade and rendered Home of $pkg" | tee -a "$out/upgrade-verdict.txt"
    exit 0
fi

await_file() {
    for attempt in {1..75}; do
        if adb shell run-as "$pkg" test -s "files/$1"; then return; fi
        if [[ "$1" != "$verdict" ]] && adb shell run-as "$pkg" test -s "files/$verdict"; then
            adb exec-out run-as "$pkg" cat "files/$verdict" >&2
            return 1
        fi
        sleep 2
    done
    echo "Timed out waiting for $1" >&2
    return 1
}

# Real OS input after a screenshot (uxrescue): a swipe that starts on a DEVELOPER button, then Android BACK.
alive() {
    sleep 2
    if ! adb shell pidof "$pkg" >/dev/null; then
        echo "FAIL: the game closed after $1" | tee "$out/verdict.txt" >&2
        adb logcat -d -s godot | grep NITRO_BACK | tail -n 20 >&2 || true
        exit 1
    fi
}

after_shot() {
    case "$1" in
        ux-dev-top)
            local x y end_y
            read -r x y end_y < <(adb exec-out run-as "$pkg" cat files/ready-ux-dev-top)
            adb shell input swipe "$x" "$y" "$x" "$end_y" 400
            ;;
        ux-dev-scrolled|ux-delete|ux-rename) adb shell input keyevent KEYCODE_BACK ;;
        ux-main-back) adb shell input keyevent KEYCODE_BACK; alive "one BACK on the main menu" ;;
        ux-gesture)
            if [[ "${NITRO_NAV:-buttons}" == gesture ]]; then
                adb shell input swipe 2 900 420 900 250      # back swipe in from the left edge
                alive "a back gesture on DEVELOPER"
            fi
            ;;
    esac
}

for shot in "${shots[@]}"; do
    await_file "ready-$shot"
    adb exec-out screencap -p > "$out/$shot.png"
    after_shot "$shot"
    adb shell run-as "$pkg" touch "files/captured-$shot"
done
await_file "$verdict"
adb shell -T run-as "$pkg" cat "files/$verdict" > "$out/verdict.txt"
cat "$out/verdict.txt"
if ! grep -aq '^PASS:' "$out/verdict.txt"; then
    echo "FAIL: the app verdict file did not contain a PASS line" >&2
    od -An -t x1 -N 256 "$out/verdict.txt" >&2
    exit 1
fi
if [[ -n "$previous" ]]; then
    compare_save_fixtures after-runtime | tee "$out/upgrade-verdict.txt"
    echo "PASS: signed $previous_version to $target_version in-place upgrade of $pkg" | tee -a "$out/upgrade-verdict.txt"
fi
/usr/bin/python3 - "$out" "${#shots[@]}" <<'PYCODE'
from pathlib import Path
import sys
from PIL import Image
shots = list(Path(sys.argv[1]).glob("*.png"))
assert len(shots) == int(sys.argv[2])
for path in shots:
    with Image.open(path) as image:
        w, h = image.size
        scene = image.crop((w//12, h//7, w*11//12, h*3//4)).convert("RGB")
        assert len(set(scene.resize((256, 256)).getdata())) > 100, f"Missing rendered scene in {path}"
PYCODE
