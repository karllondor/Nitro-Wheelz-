#!/usr/bin/env bash
# Use a single emulator serially and retain either result when the other check fails.
set -u
status=0
NITRO_PKG=com.karllondor.nitrowheelz.lab.renderer89.gl bash tools/android_integration_smoke.sh || status=1
if python3 tools/android_renderer_lab.py --method mobile --serial "$(adb get-serialno)" --out "$RUNNER_TEMP/probes/direct"; then
  if adb install --no-streaming "$RUNNER_TEMP/playable/Nitro-Wheelz-Renderer-LAB-Vulkan-Direct.apk"; then
    adb shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p com.karllondor.nitrowheelz.lab.renderer89.direct
    NITRO_ANDROID_OUT=builds/integration-android-direct NITRO_PKG=com.karllondor.nitrowheelz.lab.renderer89.direct bash tools/android_integration_smoke.sh || status=1
  else
    status=1
  fi
else
  status=1
fi
python3 tools/android_renderer_lab.py --serial "$(adb get-serialno)" --out "$RUNNER_TEMP/probes" || status=1
exit "$status"
