#!/usr/bin/env bash
set -euo pipefail
sdk="$(adb shell getprop ro.build.version.sdk | tr -d '\r')"
test "$sdk" = 35
test -z "$(adb shell pm path "$LAB_PACKAGE" | tr -d '\r')"
log=delivery/ANDROID-SMOKE.txt
launch() {
  adb shell pm path "$LAB_PACKAGE" | tee -a "$log"
  component="$(adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER "$LAB_PACKAGE" | tr -d '\r' | tail -1)"
  case "$component" in "$LAB_PACKAGE/"*) ;; *) exit 1 ;; esac
  adb shell am start -W -n "$component" | tr -d '\r' | tee -a "$log"
  grep -Fx 'Status: ok' "$log"
  sleep 5
  adb shell pidof "$LAB_PACKAGE" | tee -a "$log"
  adb shell dumpsys activity activities > "$RUNNER_TEMP/android-activities.txt"
  awk -v app="$LAB_PACKAGE/" '/mResumedActivity|topResumedActivity/ && index($0,app) { print; found=1; exit } END { if (!found) exit 1 }' \
    "$RUNNER_TEMP/android-activities.txt" | tee -a "$log"
}
install() {
  adb install "$@" | tr -d '\r' | tee "$RUNNER_TEMP/adb-install.txt" | tee -a "$log"
  grep -Fx Success "$RUNNER_TEMP/adb-install.txt"
}
old="$RUNNER_TEMP/previous-audio-lab.apk"
curl -fsSL --retry 3 "https://github.com/$GITHUB_REPOSITORY/releases/download/lab-five-engine-audition-81d25d0/Nitro-Wheelz-Audio-LAB-81d25d0.apk" -o "$old"
printf '%s  %s\n' 1ec0fd8402428e6c57e9085fcd045d3d4bb4dba156636e738d66562c095980ed "$old" | sha256sum -c -
apk="delivery/$LAB_APK"
printf 'ANDROID_API=%s\n' "$sdk" | tee "$log"
install "$apk"
launch
printf 'CLEAN_INSTALL_AND_FOREGROUND=PASS\n' | tee -a "$log"
adb uninstall "$LAB_PACKAGE"
install "$old"
install -r "$apk"
adb shell dumpsys package "$LAB_PACKAGE" | grep -E 'versionCode=70( |$)' | tee -a "$log"
launch
printf 'UPGRADE_AND_FOREGROUND=PASS\n' | tee -a "$log"
