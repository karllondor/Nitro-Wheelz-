#!/usr/bin/env bash
set -euo pipefail
source tools/channels.env
# The PR export is a check-only build using the stable package ID. Install
# only on the fresh CI emulator, never clear a player's files on a handset.
[[ "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" == 1 ]]
pkg="$STABLE_PACKAGE"
apks=(builds/android/*.apk)
adb install "${apks[0]}"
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
