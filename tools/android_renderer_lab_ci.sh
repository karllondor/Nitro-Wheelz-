#!/usr/bin/env bash
# Use a single emulator serially and retain either result when the other check fails.
set -u
status=0
NITRO_PKG=com.karllondor.nitrowheelz.lab.renderer89.gl bash tools/android_integration_smoke.sh || status=1
python3 tools/android_renderer_lab.py --serial "$(adb get-serialno)" --out "$RUNNER_TEMP/probes" || status=1
exit "$status"
