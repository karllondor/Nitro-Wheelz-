#!/usr/bin/env bash
# SPATIAL AUDIO 3.0 Audio LAB: clean install, upgrade from the OPUS HYBRID LAB (code 72), foreground start,
# and no GDScript errors in the app's log after start. The spatial path itself is checked on desktop Godot
# (spatial_audio_test, replay/spatial_replay_test) and in the Movie Maker captures, not on this emulator.
set -euo pipefail
sdk="$(adb shell getprop ro.build.version.sdk | tr -d '\r')"
test "$sdk" = 35
test -z "$(adb shell pm path "$LAB_PACKAGE" | tr -d '\r')"
log=delivery/ANDROID-SMOKE.txt
launch() {
  adb logcat -c
  adb shell pm path "$LAB_PACKAGE" | tee -a "$log"
  component="$(adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER "$LAB_PACKAGE" | tr -d '\r' | tail -1)"
  case "$component" in "$LAB_PACKAGE/"*) ;; *) exit 1 ;; esac
  adb shell am start -W -n "$component" | tr -d '\r' | tee -a "$log"
  grep -Fx 'Status: ok' "$log"
  sleep 8
  adb shell pidof "$LAB_PACKAGE" | tee -a "$log"
  adb shell dumpsys activity activities > "$RUNNER_TEMP/android-activities.txt"
  awk -v app="$LAB_PACKAGE/" '/mResumedActivity|topResumedActivity/ && index($0,app) { print; found=1; exit } END { if (!found) exit 1 }' \
    "$RUNNER_TEMP/android-activities.txt" | tee -a "$log"
  adb logcat -d -s godot:* > "$RUNNER_TEMP/godot-logcat.txt" || true
  if grep -E 'SCRIPT ERROR|Parse Error|Failed to load script' "$RUNNER_TEMP/godot-logcat.txt" | tee -a "$log"; then
    echo "GDSCRIPT_ERRORS_AFTER_START=FAIL" | tee -a "$log"
    exit 1
  fi
  echo "GDSCRIPT_ERRORS_AFTER_START=NONE" | tee -a "$log"
}
install() {
  adb install "$@" | tr -d '\r' | tee "$RUNNER_TEMP/adb-install.txt" | tee -a "$log"
  grep -Fx Success "$RUNNER_TEMP/adb-install.txt"
}
old="$RUNNER_TEMP/previous-audio-lab.apk"
curl -fsSL --retry 3 "https://github.com/$GITHUB_REPOSITORY/releases/download/lab-opus-hybrid-e7e02b2/Nitro-Wheelz-Audio-LAB-OPUS-HYBRID-e7e02b2.apk" -o "$old"
printf '%s  %s\n' 0801188e5539f3a524ba6a6333bc714fe6830154f45435de84bc5878a3cc2a80 "$old" | sha256sum -c -
apk="delivery/$LAB_APK"
printf 'ANDROID_API=%s\n' "$sdk" | tee "$log"
install "$apk"
launch
printf 'CLEAN_INSTALL_AND_FOREGROUND=PASS\n' | tee -a "$log"
adb uninstall "$LAB_PACKAGE"
install "$old"
install -r "$apk"
adb shell dumpsys package "$LAB_PACKAGE" | grep -E 'versionCode=73( |$)' | tee -a "$log"
launch
printf 'UPGRADE_AND_FOREGROUND=PASS\n' | tee -a "$log"
