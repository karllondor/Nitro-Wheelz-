#!/usr/bin/env bash
set -euo pipefail
# Extract the verified PR package identity. Both check-only channel IDs are supported.
[[ "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" == 1 ]]
apks=(builds/android/*.apk)
pkg=$("$ANDROID_SDK_ROOT/build-tools/35.0.1/aapt" dump badging "${apks[0]}" | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
[[ -n "$pkg" ]]
adb install --no-incremental "${apks[0]}"
adb shell wm size 540x960
adb shell wm density 240
adb shell settings put secure immersive_mode_confirmations confirmed
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell run-as "$pkg" mkdir -p files
adb shell run-as "$pkg" touch files/qa-winter.once
adb shell monkey -p "$pkg" 1
for _ in {1..180}; do
    if adb shell run-as "$pkg" test -s files/winter-device.json; then
        adb exec-out run-as "$pkg" cat files/winter-device.json > builds/winter-device.json
        cat builds/winter-device.json
        python3 -c 'import json; assert json.load(open("builds/winter-device.json"))["pass"]'
        exit 0
    fi
    sleep 2
done
adb logcat -d -s godot AndroidRuntime | tail -100
exit 1
