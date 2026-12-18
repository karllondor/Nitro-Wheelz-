extends Node
## NITRO REFERENCE DRIFT PACK 1.0 (#164) · OWNER TRAINING RECORDER (LAB only, opt-in).
##
## Records what the owner actually drove, tick by tick, without touching the race:
##  * EFFECTIVE INPUTS at 120 Hz: a node with physics priority -10 runs in the SAME physics frame just
##    before the race tick and re-applies the race's own arbitration (keyboard/controller actions, then
##    the touch overlay: joystick steer replaces the axis, pedals take the max) to the same Input and
##    touch state the race reads a moment later - only on ticks where the race steps the car.
##  * POST-STATE TELEMETRY at 120 Hz: a node with physics priority +10 reads the car, the route and the
##    contacts right after the race tick (no field is invented: what is not measured is not written).
##  * GENUINE NWR REPLAY: the production replay take of this run (30 Hz), saved with the production
##    replay store and copied into the run folder.
##  * ordered zone / gate events, NITRO CLASSIC (unchanged production score) and the experimental
##    reference score, hashes of build / physics config / car / track / layout, initial state.
## A run ends on FINISH, RETRY (race restart) or ABORT (leaving the race); partial runs are kept with
## their reason. Nothing is uploaded; nothing is overwritten (unique run ids, write-once folders).

const JUDGE = preload("res://scripts/track_intel/reference/nti_reference_judge.gd")
const REPLAY_RECORDER = preload("res://scripts/replay/replay_recorder.gd")
const REPLAY_STORE = preload("res://scripts/replay/replay_store.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const PHYS_DEV = preload("res://scripts/world/terrain/physics_dev.gd")
const RUNS = preload("res://scripts/track_intel/reference/nti_run_store.gd")
const GEOM_ADAPTERS = preload("res://scripts/track_intel/nti_adapters.gd")
const REF_SETUP = preload("res://scripts/track_intel/reference/nti_vehicle_setup.gd")
const SCHEMA := "nitro.reference_run/1"
const TICK_HZ := 120
const MAX_TICKS := 600 * TICK_HZ           # same 10 min ceiling as the replay take
const CONTACT_CLEARANCE_M := 0.03
const INPUT_COLUMNS := "tick,run_tick,dt_s,run_time_s,race_started,steer,gas,brake,handbrake,source,touch_visible,touch_joystick"
const TELEMETRY_COLUMNS := "tick,run_tick,run_time_s,x_m,y_m,vx_mps,vy_mps,speed_mps,heading_rad,yaw_rate_radps,drift_angle_deg,long_accel_mps2,lat_accel_mps2,route_s_m,lateral_d_m,band,progress,colour,in_scoring,next_target,target_error_m,clearance_min_m,contact,impact_mps,wall_hits,front_x,front_y,rear_x,rear_y,wfl_x,wfl_y,wfr_x,wfr_y,wrl_x,wrl_y,wrr_x,wrr_y,finished"

var race: Node = null
var track = null
var enabled := false
var mode := "event"                       # "practice" | "event"
var judge = null
var geometry = null                       # Phase A NitroTrackGeometry of this route (five bands)
var run_id := ""
var run_dir := ""
var status_text := ""
var last_saved: Dictionary = {}
var run_index := 0
var _pre: Node
var _post: Node
var _armed := false
var _effective := false
var _inputs := PackedStringArray()
var _telemetry := PackedStringArray()
var _run_tick := 0
var _take_ref = null
var _wall_hits := 0
var _initial := {}
var _vehicle_setup: Dictionary = {}
var _band_hint := 0.0
var _pending := {}
var _source := "device"
var on_run_saved: Callable = Callable()

func setup(p_race: Node, p_enabled: bool, p_mode: String) -> void:
    race = p_race
    track = race.track
    enabled = p_enabled
    mode = p_mode
    var info: Dictionary = CARS.info(CARS.selected())
    judge = JUDGE.new()
    judge.setup(track.layout, track, info, race.RACE_CAR_SCALE)
    geometry = GEOM_ADAPTERS.from_track(track)
    _pre = Node.new()
    _pre.name = "Recorder pre-tick (effective inputs)"
    _pre.process_physics_priority = -10
    _pre.set_script(load("res://scripts/track_intel/reference/nti_recorder_hook.gd"))
    _pre.set("callback", Callable(self, "_pre_tick"))
    add_child(_pre)
    _post = Node.new()
    _post.name = "Recorder post-tick (telemetry)"
    _post.process_physics_priority = 10
    _post.set_script(load("res://scripts/track_intel/reference/nti_recorder_hook.gd"))
    _post.set("callback", Callable(self, "_post_tick"))
    add_child(_post)
    _arm()

func _arm() -> void:
    judge.reset()
    _inputs = PackedStringArray()
    _telemetry = PackedStringArray()
    _run_tick = 0
    _take_ref = race.replay_recorder.take if race.replay_recorder != null else null
    _wall_hits = int(race.wall_collision_count)
    _band_hint = 0.0
    _vehicle_setup = REF_SETUP.snapshot(race)
    _initial = {"position_m": [race.model.position.x, race.model.position.y], "heading_rad": race.model.heading,
        "speed_mps": race.model.speed_mps(), "start_index": track.start_index, "seed": int(_track_raw().get("seed", 0))}
    run_index += 1
    run_id = ""
    _armed = true
    if enabled:
        var q: Dictionary = RUNS.quota()
        if bool(q["full"]):
            status_text = "RECORDER FULL: %.0f MB used of %.0f MB. Export and delete runs; nothing was overwritten." % [q["used_mb"], q["quota_mb"]]
            enabled = false
        else:
            run_id = RUNS.new_run_id(str(track.track_id), CARS.selected())
            status_text = "REC armed · %s" % run_id + (" · storage %.0f%% used" % q["percent"] if float(q["percent"]) >= 80.0 else "")

## Pre-tick: the race's own early-out conditions and input arbitration, on the same frame state.
func _pre_tick(delta: float) -> void:
    if race == null or not is_instance_valid(race):
        return
    if race.replay_recorder != null and race.replay_recorder.take != _take_ref:
        # the race restarted (RETRY from pause or from the results screen): close the previous run with
        # its own take if it was still open, then arm a new run
        if _armed:
            _finish_run("RETRY")
        _arm()
    _effective = race.venue_ready and not race.paused and not race.finished and race.park == null and race.net == null
    if not _effective:
        return
    var steer: float = Input.get_axis("steer_left", "steer_right")
    var gas: float = Input.get_action_strength("throttle")
    var brake: float = Input.get_action_strength("brake")
    var hand: float = Input.get_action_strength("handbrake")
    var touch = race.touch
    var tv: bool = touch != null and touch.visible
    var joy: bool = tv and touch.active_joystick
    if tv:
        if touch.active_joystick:
            steer = touch.steer
        gas = maxf(gas, touch.throttle)
        brake = maxf(brake, touch.brake)
        hand = maxf(hand, touch.handbrake)
    _source = "touch" if tv and (joy or touch.throttle > 0.0 or touch.brake > 0.0 or touch.handbrake > 0.0) else "device"
    _pending = {"steer": steer, "gas": gas, "brake": brake, "hand": hand}
    if enabled and _run_tick < MAX_TICKS:
        _inputs.append("%d,%d,%.6f,%.6f,%d,%.6f,%.6f,%.6f,%.6f,%s,%d,%d" % [Engine.get_physics_frames(), _run_tick, delta,
            race.time_elapsed, int(race.race_started), steer, gas, brake, hand, _source, int(tv), int(joy)])

## Post-tick: car, route, contacts and the ordered judge after the race stepped.
func _post_tick(_delta: float) -> void:
    if not _effective or race == null or not is_instance_valid(race):
        return
    var m = race.model
    var pos: Vector2 = m.position
    var hits_now: int = int(race.wall_collision_count)
    var impact := 0.0
    if hits_now != _wall_hits and _take_ref != null and _take_ref.impacts.size() >= 2:
        impact = float(_take_ref.impacts[_take_ref.impacts.size() - 1])
    _wall_hits = hits_now
    var pts: Dictionary = judge.body_points(pos, m.heading)
    var hint: int = int(track.sample_info(pos)["index"])
    var fwd := Vector2(sin(m.heading), -cos(m.heading))
    var rgt := Vector2(cos(m.heading), sin(m.heading))
    var probes := PackedVector2Array()
    for o in track.BODY_PROBES:
        probes.append(pos + fwd * (o.x * track.body_half_length) + rgt * (o.y * track.body_half_width))
    # 1.5: same value as the minimum of wall_clearance() over the probes, searched only where it can matter
    var clearance: float = track.wall_clearance_min(probes, hint)
    var contact: bool = clearance <= CONTACT_CLEARANCE_M
    var tick := {"t": race.time_elapsed, "pos": pos, "heading": m.heading, "speed": m.speed_mps(), "angle": m.drift_angle,
        "gas": _pending.get("gas", 0.0), "brake": _pending.get("brake", 0.0), "hand": _pending.get("hand", 0.0),
        "steer": _pending.get("steer", 0.0), "contact": contact, "impact": impact, "clearance": clearance}
    if race.race_started:
        judge.step(tick)
    var tgt: Dictionary = judge.target_info(pos, m.heading)
    var band := 0
    if geometry != null:
        var pr: Dictionary = geometry.project_near(Vector3(pos.x, 0.0, pos.y), judge.s, 30.0)
        if not pr.is_empty() and pr.has("k"):
            band = geometry.zone_of(int(pr["k"]), float(pr.get("offset", 0.0)))
    if enabled and _run_tick < MAX_TICKS:
        _telemetry.append("%d,%d,%.6f,%.4f,%.4f,%.4f,%.4f,%.4f,%.6f,%.6f,%.4f,%.4f,%.4f,%.3f,%.4f,%d,%.6f,%s,%d,%s,%.4f,%.4f,%d,%.3f,%d,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%d" % [
            Engine.get_physics_frames(), _run_tick, race.time_elapsed, pos.x, pos.y, m.velocity.x, m.velocity.y, m.speed_mps(),
            m.heading, m.yaw_rate, m.drift_angle, race.long_accel, race.lat_accel, judge.s, judge.d, band,
            judge.s / maxf(1.0, track.length_metres), track.layout.colour_at(judge.s), int(judge.scoring_started and not judge.finished),
            tgt["zone"], float(tgt["error_m"]), minf(clearance, 99.0), int(contact), impact, hits_now,
            pts["front"].x, pts["front"].y, pts["rear"].x, pts["rear"].y, pts["wheel_fl"].x, pts["wheel_fl"].y,
            pts["wheel_fr"].x, pts["wheel_fr"].y, pts["wheel_rl"].x, pts["wheel_rl"].y, pts["wheel_rr"].x, pts["wheel_rr"].y,
            int(race.finished)])
    _run_tick += 1
    if race.finished and _armed:
        _finish_run("FINISHED")

func _exit_tree() -> void:
    if _armed and race != null:
        _finish_run("ABORT")

func _track_raw() -> Dictionary:
    var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(track.track_data_path))
    return d if d is Dictionary else {}

func classic_score() -> Dictionary:
    return {"name": "NITRO CLASSIC (production scorer, unchanged)", "total": int(race.lap_score), "banked": int(race.scorer.total),
        "best_chain": int(race.scorer.best_chain), "transitions": int(race.scorer.transitions), "chains_lost": int(race.scorer.chains_lost),
        "time_s": snappedf(race.time_elapsed, 0.001)}

func reference_report() -> Dictionary:
    return judge.report()

## Close the current run. reason: FINISHED | RETRY | ABORT. Returns the saved summary (or {}).
func _finish_run(reason: String) -> Dictionary:
    _armed = false
    if not enabled or run_id == "":
        return {}
    if _run_tick == 0 and _inputs.is_empty():
        status_text = "run %s not saved: no tick was driven" % run_id
        return {}
    var replay_bytes := PackedByteArray()
    var replay_note := ""
    if _take_ref != null:
        var tmp = REPLAY_RECORDER.new()
        tmp.take = _take_ref
        var snap = tmp.snapshot()
        if snap != null and REPLAY_STORE.save(snap, true) != "":
            replay_bytes = FileAccess.get_file_as_bytes(REPLAY_STORE.DIR.path_join(REPLAY_STORE.LAST))
        else:
            replay_note = "replay not saved: " + (REPLAY_STORE.last_error if snap != null else "take shorter than two frames (the run clock never started)")
    var report: Dictionary = reference_report()
    var classic: Dictionary = classic_score()
    var manifest := _manifest(reason, report, classic, replay_note)
    var files := {
        "track.json": FileAccess.get_file_as_bytes(track.track_data_path),
        "reference_layout.json": FileAccess.get_file_as_bytes(track.track_data_path.get_basename() + ".layout.json"),
        "inputs.csv.gz": ("\n".join(PackedStringArray([INPUT_COLUMNS]) + _inputs) + "\n").to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP),
        "telemetry.csv.gz": ("\n".join(PackedStringArray([TELEMETRY_COLUMNS]) + _telemetry) + "\n").to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP),
        "events.json": JSON.stringify({"run_id": run_id, "events": judge.events}, " ").to_utf8_buffer(),
        "report.json": JSON.stringify({"run_id": run_id, "nitro_classic": classic, "reference_score": report}, " ").to_utf8_buffer(),
    }
    if not replay_bytes.is_empty():
        files["run.nwr"] = replay_bytes
    var saved: Dictionary = RUNS.write_run(run_id, manifest, files)
    last_saved = saved
    status_text = ("SAVED %s (%s)" % [run_id, reason]) if bool(saved.get("ok", false)) else ("SAVE FAILED %s: %s" % [run_id, saved.get("error", "")])
    if on_run_saved.is_valid():
        on_run_saved.call(saved)
    return saved

## The zones exactly as this run judged them (1.5: outer zones may span their whole corner, see
## nti_reference_layout.apply_corner_spans; the layout file itself is unchanged).
func _zones_bound() -> Dictionary:
    var out := []
    for z in track.layout.zones:
        out.append({"id": z["id"], "kind": z["kind"], "s_m": snappedf(float(z["s"]), 0.01), "s0_m": snappedf(float(z["s0"]), 0.01),
            "s1_m": snappedf(float(z["s1"]), 0.01), "length_m": snappedf(float(z["length"]), 0.01),
            "length_source": str(z.get("length_source", "layout file"))})
    return {"rule": str(track.layout.get("zone_rule")), "zones": out}

func _manifest(reason: String, report: Dictionary, classic: Dictionary, replay_note: String) -> Dictionary:
    var variant: String = CARS.selected()
    var info: Dictionary = CARS.info(variant)
    var build := {"label": "development tree", "commit": "development tree"}
    if FileAccess.file_exists("res://nti_lab_build.json"):
        var b: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://nti_lab_build.json"))
        if b is Dictionary:
            build = b
    var profile_text: String = FileAccess.get_file_as_string(str(info.get("profile", "")))
    var physics := {"car_profile_sha256": FileAccess.get_sha256(str(info.get("profile", ""))),
        "dev_physics": PHYS_DEV.load_settings(), "physics_ticks_per_second": Engine.physics_ticks_per_second,
        "model_substeps_per_tick": 2, "race_car_scale": race.RACE_CAR_SCALE,
        "body_half_length_m": track.body_half_length, "body_half_width_m": track.body_half_width}
    physics["vehicle_setup"] = _vehicle_setup.duplicate(true)
    # REF LAB 1.9 PHYSICS LAB: the variant is always recorded (top level); a non-STOCK variant also enters the
    # hashed physics config, so a STOCK run keeps the 1.8 hash and an experimental run never shares it
    var lab: Dictionary = race.get_meta("nti_physics_lab", {}) if race.has_meta("nti_physics_lab") else {}
    if lab.is_empty():
        lab = {"variant": "A", "label": "STOCK", "changed": [], "note": "PHYSICS LAB not applied (A STOCK)"}
    if str(lab.get("variant", "A")) != "A":
        physics["physics_lab"] = lab.duplicate(true)
    var lay_path: String = track.track_data_path.get_basename() + ".layout.json"
    return {"schema": SCHEMA, "run_id": run_id, "created": Time.get_datetime_string_from_system(true) + "Z",
        "build": build, "game_version": str(ProjectSettings.get_setting("application/config/version", "")),
        "physics_config_sha256": JSON.stringify(physics, "", true).sha256_text(), "physics_config": physics,
        "physics_lab": lab.duplicate(true),
        "car": {"variant": variant, "name": info.get("name", ""), "paint": info.get("paint", ""), "profile": info.get("profile", ""),
            "profile_sha256": physics["car_profile_sha256"], "length_m": info.get("length", 0.0), "width_m": info.get("width", 0.0),
            "wheelbase_m": info.get("wheelbase", 0.0), "profile_bytes": profile_text.length()},
        "track": {"id": track.track_id, "name": track.display_name, "path": track.track_data_path,
            "sha256": FileAccess.get_sha256(track.track_data_path), "layout_path": lay_path, "layout_sha256": FileAccess.get_sha256(lay_path),
            "ref_id": track.layout.ref_id, "dna": track.dna_report.get("dna", ""), "length_m": track.length_metres,
            "geometry_hash": geometry.geometry_hash() if geometry != null else "", "direction": "official (start -> finish as drawn)"},
        "zones_bound": _zones_bound(),
        "environment": {"season": "summer" if race.season == 0 else str(race.season), "time_of_day": race.time_of_day},
        "mode": mode, "input_source_last": _source, "tick_rate_hz": TICK_HZ, "replay_hz": 30,
        "rows": {"inputs": _inputs.size(), "telemetry": _telemetry.size()},
        "alignment": "inputs.tick == telemetry.tick == Godot physics frame; run_tick counts this run's driven ticks from 0; inputs are sampled before the race tick, telemetry after it, both only on ticks where the race steps the car",
        "initial_state": _initial,
        "completion": {"status": reason, "reference_status": report.get("status", ""), "finished": bool(race.finished), "time_s": snappedf(race.time_elapsed, 0.001)},
        "scores": {"nitro_classic": classic.get("total", 0), "reference_score": report.get("total", 0.0), "reference_version": report.get("version", "")},
        "replay": {"file": "run.nwr", "note": replay_note, "format": "production NWR (replay_store.gd VERSION %d)" % REPLAY_STORE.VERSION},
        "units": {"position": "m (world x, world z as y)", "heading": "rad, 0 = facing -y, + clockwise (drive_model.gd)",
            "drift_angle": "deg, signed (drive_model.gd)", "lateral_d": "m, + = right of travel", "route_s": "m along the reference route (ordered)",
            "band": "Phase A five-zone band 1..5 (0/6 beyond the legal edge)", "inputs": "normalised 0..1 (steer -1..1, + = right)"},
        "owner": {"classification": "UNCLASSIFIED", "note": ""},
        "not_training": "Owner-driven reference data. No autonomous training was started by this LAB."}
