#!/usr/bin/env bash
# Run only against the disposable AVD started by the PR/manual preflight.
set -euo pipefail
serial=$(adb get-serialno)
proof="$RUNNER_TEMP/black-box-proof"
python3 tools/android_black_box_picker.py --serial "$serial" --apk "$RUNNER_TEMP"/black-box-picker/*.apk --out "$proof" --remove-fixture
python3 tools/android_black_box_endurance.py --serial "$serial" --mode on --seconds "$BLACK_BOX_SECONDS" --cycles "$BLACK_BOX_CYCLES" --apk "$RUNNER_TEMP"/black-box-endurance/*.apk --out "$proof"
if [[ "$BLACK_BOX_SECONDS" == 3600 ]]; then
    for mode in off on; do
        python3 tools/android_black_box_endurance.py --serial "$serial" --mode "$mode" --seconds 120 --cycles 12 --apk "$RUNNER_TEMP"/black-box-paired/*-"$mode"-*.apk --out "$proof/paired"
    done
    python3 tools/black_box_endurance.py --compare-only --out "$proof/paired"
fi
