#!/usr/bin/env bash
# Exercise the actual APKs as well as the instrumented benchmark in the same AVD.
set -u
status=0
for variant in mobile gl; do
  pkg=com.karllondor.nitrowheelz.lab.renderer89
  apk="$RUNNER_TEMP/playable/Nitro-Wheelz-Renderer-LAB.apk"
  if [[ "$variant" == gl ]]; then
    pkg="$pkg.gl"
    apk="$RUNNER_TEMP/playable/Nitro-Wheelz-Renderer-LAB-GL.apk"
  fi
  if adb install --no-streaming "$apk" && adb shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$pkg"; then
    NITRO_ANDROID_OUT="builds/integration-android-$variant" NITRO_PKG="$pkg" bash tools/android_integration_smoke.sh || status=1
    adb shell am force-stop "$pkg"
  else
    status=1
  fi
done
python3 tools/android_renderer_lab.py --serial "$(adb get-serialno)" --out "$RUNNER_TEMP/probes" || status=1
exit "$status"
