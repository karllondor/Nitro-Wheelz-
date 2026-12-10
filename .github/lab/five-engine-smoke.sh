#!/usr/bin/env bash
set -euo pipefail
sdk="$(adb shell getprop ro.build.version.sdk | tr -d '\r')"
test "$sdk" = 35
test -z "$(adb shell pm path "$LAB_PACKAGE" | tr -d '\r')"
adb install "delivery/$LAB_APK" | tee delivery/ANDROID-SMOKE.txt
grep -Fx Success delivery/ANDROID-SMOKE.txt
adb shell pm path "$LAB_PACKAGE" | tee -a delivery/ANDROID-SMOKE.txt
component="$(adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER "$LAB_PACKAGE" | tr -d '\r' | tail -1)"
case "$component" in "$LAB_PACKAGE/"*) ;; *) exit 1 ;; esac
adb shell am start -W -n "$component" | tr -d '\r' | tee -a delivery/ANDROID-SMOKE.txt
grep -Fx 'Status: ok' delivery/ANDROID-SMOKE.txt
sleep 5
adb shell pidof "$LAB_PACKAGE" | tee -a delivery/ANDROID-SMOKE.txt
adb shell dumpsys activity activities > "$RUNNER_TEMP/android-activities.txt"
awk -v app="$LAB_PACKAGE/" '/mResumedActivity|topResumedActivity/ && index($0,app) { print; found=1; exit } END { if (!found) exit 1 }' \
  "$RUNNER_TEMP/android-activities.txt" | tee -a delivery/ANDROID-SMOKE.txt
printf 'ANDROID_API=%s\nINSTALL_AND_FOREGROUND=PASS\n' "$sdk" | tee -a delivery/ANDROID-SMOKE.txt
