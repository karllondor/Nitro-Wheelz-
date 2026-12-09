#!/usr/bin/env bash
set -euo pipefail
apk="Winter-A120-$VARIANT.apk"
aapt=$(find "$ANDROID_HOME/build-tools" -name aapt2 | sort -V | tail -1)
package=$("$aapt" dump badging "$apk" | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
test -n "$package"
adb install --no-incremental "$apk"
adb shell settings put secure immersive_mode_confirmations confirmed
adb shell wm dismiss-keyguard
adb logcat -c
adb shell monkey -p "$package" -c android.intent.category.LAUNCHER 1
ready=false
for attempt in {1..40}; do
    adb logcat -d -s godot AndroidRuntime > android-startup.log
    if grep -Fq -- "$EXPECT_ENGINE - Using Device" android-startup.log &&
        grep -q 'NITRO_BACK .* APP START' android-startup.log; then
        ready=true
        break
    fi
    sleep 2
done
cat android-startup.log
test "$ready" = true
adb shell pidof "$package"
if grep -Eq 'FATAL EXCEPTION|SCRIPT ERROR|VkResult error' android-startup.log; then
    exit 1
fi
