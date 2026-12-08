#!/usr/bin/env bash
# Run only against the disposable AVD started by the PR/manual preflight.
set -euo pipefail
serial=$(adb get-serialno)
proof="$RUNNER_TEMP/black-box-proof"
status=0
# Set up only the disposable AVD, before starting the measured app.
adb -s "$serial" shell settings put secure immersive_mode_confirmations confirmed
# The CI image is dedicated to this test. Keep its display awake through the hour.
adb -s "$serial" shell svc power stayon true
adb -s "$serial" shell input keyevent KEYCODE_WAKEUP
adb -s "$serial" shell wm dismiss-keyguard
python3 tools/android_black_box_picker.py --serial "$serial" --apk "$RUNNER_TEMP"/black-box-picker/*.apk --out "$proof" --remove-fixture || status=1
python3 tools/android_black_box_endurance.py --serial "$serial" --mode on --seconds "$BLACK_BOX_SECONDS" --cycles "$BLACK_BOX_CYCLES" --apk "$RUNNER_TEMP"/black-box-endurance/*.apk --out "$proof" || status=1
if [[ "${BLACK_BOX_PAIRS:-false}" == true ]]; then
    for leg in pair-1/off pair-1/on pair-2/on pair-2/off; do
        mode=${leg#*/}
        python3 tools/android_black_box_endurance.py --serial "$serial" --mode "$mode" --clean-fixture --seconds 120 --cycles 12 --apk "$RUNNER_TEMP"/black-box-paired/*-"$mode"-*.apk --out "$proof/${leg%/*}" || status=1
    done
    python3 tools/black_box_endurance.py --balanced-only --out "$proof" || status=1
fi
exit "$status"
