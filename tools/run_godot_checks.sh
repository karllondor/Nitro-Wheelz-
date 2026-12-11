#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="$(printenv GODOT_BIN || true)"
if [ -z "$GODOT_BIN" ]; then GODOT_BIN=godot; fi
if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
    echo "BLOCKED: Godot missing; set GODOT_BIN=/path/to/Godot" >&2
    exit 2
fi
EXPECTED="$(cat .godot-version)"
EXPECTED_BASE="$(printf '%s' "$EXPECTED" | sed 's/-stable/.stable/')"
ACTUAL="$("$GODOT_BIN" --version)"
case "$ACTUAL" in
    "$EXPECTED_BASE"*) echo "PINNED: $ACTUAL";;
    *) echo "FAIL: need $EXPECTED but found $ACTUAL" >&2; exit 3;;
esac
python3 tools/check_project.py
LOG_DIR="$(mktemp -d)"
trap 'rm -rf "$LOG_DIR"' EXIT
# A test prints exactly one final "PASS:" line and then quits. The headless
# engine sometimes never finishes shutting down after that: the Dummy audio
# driver thread spins while the main thread joins it (gdb, v0.1.29: main in
# pthread_join, the audio thread at 100 % CPU). The checks themselves have
# completed by then, so a process still alive 20 s after its PASS line is
# killed and reported as a WARNING (never silently). A hang before PASS, an
# error line or a non-zero exit is still a failure.
check_log() {
    if grep -Eq 'SCRIPT ERROR|ERROR:|FAIL:' "$LOG_DIR/$1.log"; then
        echo "FAIL: Godot reported runtime/parse errors in $1" >&2
        exit 4
    fi
}

run_spec() {
    local spec="$1" limit="$2" log="$LOG_DIR/$1.log"
    local entry=(--script "res://tests/$spec.gd")
    local replay_clock=()
    mkdir -p "$(dirname "$log")"
    if [[ "$spec" == replay/* ]]; then replay_clock=(--fixed-fps 60); fi
    if [ "$spec" = task05_camera_loading_test ]; then
        # Launch the scene so the race takes the normal asynchronous load path.
        entry=("res://tests/$spec.tscn")
    fi
    if [ "$spec" = replay/studio_test ]; then entry=("res://tests/$spec.tscn"); fi
    if [ "$spec" = replay/black_box_test ]; then entry+=(-- --black-box-on); fi
    : > "$log"
    "$GODOT_BIN" --headless --audio-driver Dummy --path game "${replay_clock[@]}" "${entry[@]}" > "$log" 2>&1 &
    local pid=$! start=$SECONDS passed_at=-1 code=0
    while kill -0 "$pid" 2>/dev/null; do
        if [ "$passed_at" -lt 0 ] && grep -q '^PASS:' "$log"; then passed_at=$SECONDS; fi
        if [ "$passed_at" -ge 0 ] && [ $((SECONDS - passed_at)) -ge 20 ]; then
            kill -9 "$pid" 2>/dev/null || true
            wait "$pid" 2>/dev/null || true
            cat "$log"
            echo "WARNING: $spec printed PASS but the engine did not exit within 20 s (headless audio-thread shutdown hang); process killed after its checks had completed"
            return 0
        fi
        if [ $((SECONDS - start)) -ge "$limit" ]; then
            kill -9 "$pid" 2>/dev/null || true
            wait "$pid" 2>/dev/null || true
            cat "$log"
            echo "FAIL: $spec did not finish within ${limit}s" >&2
            return 5
        fi
        sleep 1
    done
    if wait "$pid"; then code=0; else code=$?; fi
    cat "$log"
    if [ "$code" -ne 0 ]; then
        echo "FAIL: $spec exited with code $code" >&2
        return 6
    fi
}

for spec in import smoke_test input_test driving_test mobile_visual_test track_dna_test benchmark_track_test generated_track_test editor_results_test brand_pause_surface_test garage_audio_test dynamic_camera_test visual_identity_test track_builder_test drift_scoring_test engine_audio_test wall_body_test results_screen_test main_menu_test car_profiles_test audio_regression_test editor_geometry_test hud_layout_test procedural_world_test e30_factory_car_test factory_models_test builder_touch_test wheel_visual_test track_records_test terrain_world_test terrain_scenery_test terrain_builder_test terrain_physics_test terrain_route_minimap_test wheel_smoke_test wheel_factory_v2_test a86_cars_test a86_drive_test kaiju_handling_test terrain_water_road_test terrain_water_footprint_test vegetation_stability_test loading_screen_test car_factory_default_test driver_profile_test player_profile_test gas_pedal_shape_test track_details_test car_performance_test park_layout_test park_site_test park_stunt_test production_lighting_test desktop_hud_layout_test park_damage_test park_tutorial_test physics_modes_test white_lada_test android_start_test park_navigation_test event_workshop_test net_session_test net_race_test net_remote_view_test multiplayer_lobby_test node_editor_open_test terrain_integration_matrix_test integration_boundary_test three_circuits_test qa_hotfix_test track_management_test android_ux_rescue_test gas_pedal_visual_test minimap_marker_test scoring_palette_test forest_lab_factory_test terrain_forest_lab_test forest_lab_designer_test environment_polish_test render_quality_test task01d_image_quality_test task01d_integration_test task01e_shadow_proxy_test pause_single_press_test ui_desktop_layout_test ui_v2_polish_test ui_icons_test ui_design_system_test audio_lifecycle_test audio_synth_golden_test task05_camera_skid_test task05_camera_loading_test ui_v2_hud_contract ui_v2_touch_contract ui_v2_map_projection_test; do
    echo "START TEST: $spec"
    LIMIT=45
    case "$spec" in
        terrain_*|task01d_*|render_quality_test|environment_polish_test|task05_camera_loading_test|wall_body_test|procedural_world_test|ui_desktop_layout_test|ui_v2_polish_test|ui_v2_map_projection_test) LIMIT=150;;
    esac
    if [ "$spec" = import ]; then
        timeout 45s "$GODOT_BIN" --headless --path game --editor --import 2>&1 | tee "$LOG_DIR/$spec.log"
    else
        run_spec "$spec" "$LIMIT"
    fi
    check_log "$spec"
done

mkdir -p "$LOG_DIR/welcome-submission"
echo "START TEST: welcome_submission_test (fresh profile)"
XDG_DATA_HOME="$LOG_DIR/welcome-submission" run_spec welcome_submission_test 45
check_log welcome_submission_test

mkdir -p "$LOG_DIR/quick-panel"
echo "START TEST: dev_quick_panel_test (fresh profile)"
XDG_DATA_HOME="$LOG_DIR/quick-panel" run_spec dev_quick_panel_test 90
check_log dev_quick_panel_test

mkdir -p "$LOG_DIR/five-voice"
echo "START TEST: opus21_panel_integration_test (fresh profile)"
XDG_DATA_HOME="$LOG_DIR/five-voice" run_spec opus21_panel_integration_test 90
check_log opus21_panel_integration_test

mkdir -p "$LOG_DIR/task02a"
echo "START TEST: task02a_menus_editors_test (fresh profile)"
XDG_DATA_HOME="$LOG_DIR/task02a" run_spec task02a_menus_editors_test 90
check_log task02a_menus_editors_test

echo "START TEST: task_c_arch_rays"
run_spec task_c_arch_rays 45
check_log task_c_arch_rays

# Creative Tools starts with an empty workspace. Earlier suites intentionally
# leave drafts, saved tracks and player choices in the shared test profile.
mkdir -p "$LOG_DIR/creative-tools" "$LOG_DIR/creative-navigation"
echo "START TEST: creative_tools_test (fresh profile)"
XDG_DATA_HOME="$LOG_DIR/creative-tools" run_spec creative_tools_test 150
check_log creative_tools_test
echo "START TEST: creative_tools_navigation_test (fresh profile)"
XDG_DATA_HOME="$LOG_DIR/creative-navigation" PERSIST_CHECK="" run_spec creative_tools_navigation_test 150
check_log creative_tools_navigation_test
echo "START TEST: creative_tools_navigation_test (cold process, saved profile)"
XDG_DATA_HOME="$LOG_DIR/creative-navigation" PERSIST_CHECK=read run_spec creative_tools_navigation_test 45
check_log creative_tools_navigation_test

echo "START TEST: vehicle_glass_shadow_test (fresh profile)"
mkdir -p "$LOG_DIR/glass-shadow"
XDG_DATA_HOME="$LOG_DIR/glass-shadow" run_spec vehicle_glass_shadow_test 45
check_log vehicle_glass_shadow_test

# Completed results must survive a fresh process, including generated layouts
# absent from My Tracks. Keep this fixture isolated from the rest of the suite.
mkdir -p "$LOG_DIR/event-results"
echo "START TEST: event_results_persistence_test (fresh profile)"
XDG_DATA_HOME="$LOG_DIR/event-results" PERSIST_CHECK="" run_spec event_results_persistence_test 180
check_log event_results_persistence_test
echo "START TEST: event_results_persistence_test (cold process, saved profile)"
XDG_DATA_HOME="$LOG_DIR/event-results" PERSIST_CHECK=read run_spec event_results_persistence_test 45
check_log event_results_persistence_test

# Exercise the combined feature contracts, not only their original isolated PRs.
for spec in integration_a86_lamps_test vehicle_lighting_task04_test task06_crossover_test touge_markings_barriers_test touge_marking_geometry_test experimental_labs_navigation_test replay/wheel_contact_parity; do
    echo "START TEST: $spec (fresh integration profile)"
    mkdir -p "$LOG_DIR/feature-profiles/$spec"
    XDG_DATA_HOME="$LOG_DIR/feature-profiles/$spec" run_spec "$spec" 150
    check_log "$spec"
done

# Recording creates the take consumed by the studio. The contract and storage
# checks each get their own profile so they cannot replace that fixture.
mkdir -p "$LOG_DIR/replay-profile" "$LOG_DIR/replay-integration" "$LOG_DIR/replay-storage"
echo "START TEST: replay/integration_test (fresh integration profile)"
XDG_DATA_HOME="$LOG_DIR/replay-integration" run_spec replay/integration_test 150
check_log replay/integration_test
for spec in replay/recording_test replay/studio_test replay/car_swap_test replay/photo_pro_test; do
    echo "START TEST: $spec (isolated replay profile)"
    XDG_DATA_HOME="$LOG_DIR/replay-profile" REPLAY_TEST_TASK09=1 run_spec "$spec" 150
    check_log "$spec"
done
echo "START TEST: replay/storage_test (fresh storage profile)"
XDG_DATA_HOME="$LOG_DIR/replay-storage" run_spec replay/storage_test 150
check_log replay/storage_test

# The device-only script normally loads dynamically from an adb debug marker.
"$GODOT_BIN" --headless --path game --check-only --script res://tests/winter_device.gd
mkdir -p "$LOG_DIR/winter-profile"
XDG_DATA_HOME="$LOG_DIR/winter-profile" run_spec winter_lab_test 150
check_log winter_lab_test

for spec in snow_map_test winter3_profile_test winter3_profile_stream_test snow_wheels_test snow_spray_test snow_crossover_test net_snow_pacing_test replay/snow_deformation_test; do
    echo "START TEST: $spec"
    XDG_DATA_HOME="$LOG_DIR/snow-dynamic/$spec" run_spec "$spec" 150
    check_log "$spec"
done
mkdir -p "$LOG_DIR/snow-routes"
for state in write read; do
    echo "START TEST: snow_routes_test (cold $state)"
    XDG_DATA_HOME="$LOG_DIR/snow-routes" SNOW_COLD="$state" run_spec snow_routes_test 150
    check_log snow_routes_test
done

GODOT_BIN="$GODOT_BIN" python3 tools/test_net_rounds.py
GODOT_BIN="$GODOT_BIN" python3 tools/test_net_rounds.py --park
GODOT_BIN="$GODOT_BIN" python3 tools/test_net_rounds.py --damage
echo "START TEST: Replay Studio Black Box"
XDG_DATA_HOME="$LOG_DIR/replay-profile" run_spec replay/black_box_test 150
check_log replay/black_box_test
echo "START TEST: Black Box storage, recovery, privacy and UI"
GODOT_BIN="$GODOT_BIN" python3 tools/test_black_box.py
GODOT_BIN="$GODOT_BIN" python3 tools/test_net_rounds.py --snow
echo "PASS: Godot import, real scenes, input and driving regressions"
echo "NOT RUN: Xbox real controller, Android, Windows export and physical device performance"

