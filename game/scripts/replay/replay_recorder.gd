extends RefCounted
const Take = preload("replay_take.gd")
const Store = preload("replay_store.gd")
const Cars = preload("res://scripts/vehicles/car_catalog.gd")
const REF_SETUP = preload("res://scripts/track_intel/reference/nti_vehicle_setup.gd")
const Dev = preload("res://scripts/dev_settings.gd")
var take: Take
var next_frame := 0
var previous_position := Vector3.ZERO
var previous_left := Vector2.INF
var last_wheel_angle := 0.0
var spin := 0.0
var rear_spin := 0.0
var last_rear := 0.0
var hit_count := 0
var pending_smoke := PackedFloat32Array()
var smoke_on := false
var cut_pending := false
var completed := false
var storage_notice := ""

func begin(race) -> void:
    take = Take.new()
    var variant := Cars.selected()
    var layout := FileAccess.get_file_as_string(race.track.track_data_path)
    var raw: Dictionary = JSON.parse_string(layout)
    var kind := "factory" if race.car_root is NitroGlbCar else ("coupe" if race.car_root is NitroCoupeLowPoly else "lada")
    var cosmetic := {}
    if kind == "factory":
        for key in Cars.COSMETICS.SAVE_FIELDS:
            cosmetic[key] = str(race.car_root.cosmetic.get(key, ""))
    var info := Cars.info(variant)
    take.meta = {"track_id":race.track.track_id, "title":race.track.display_name,
        "track_path":race.track.track_data_path, "layout_sha256":FileAccess.get_sha256(race.track.track_data_path),
        "seed":raw.get("seed",0), "car":variant, "car_kind":kind, "cosmetics":cosmetic,
        "car_sha256":FileAccess.get_sha256(info.get("factory_model",info.profile) if kind == "factory" else info.profile),
        "preset":race.time_of_day, "game_version":ProjectSettings.get_setting("application/config/version"),
        "created":Time.get_datetime_string_from_system(), "scale":race.car_root.scale.x}
    if REF_SETUP.active():
        take.meta["ref_lab_setup"] = REF_SETUP.snapshot(race)
    take.meta["spin_radius"] = race.wheel_contact.radii[0] * (1.0 if kind == "factory" else -1.0)
    var atmosphere: Dictionary = race.race_environment.atmosphere_state()
    if not atmosphere.is_empty():
        take.meta["atmosphere"] = atmosphere
    pending_smoke.clear()
    smoke_on = not race.tyre_smoke.is_empty() and race.tyre_smoke[0].emitting
    if smoke_on:
        pending_smoke.append(0.0)
    take.meta["conditions"] = race.Season.snapshot(race.season)
    take.dynamic_snow = race.snow_drive != null
    next_frame = 1
    completed = false
    storage_notice = ""
    hit_count = race.wall_collision_count
    previous_left = Vector2.INF
    previous_position = race.car_root.position
    last_wheel_angle = race.car_root.rolling_wheels[0].rotation.x
    spin = last_wheel_angle
    if not race.rear_wheels.is_empty():
        last_rear = race.rear_wheels[0].rotation.x
        rear_spin = last_rear
    cut_pending = false
    _frame(race, 0.0, 0.0, 0.0, 0.0, race.last_progress, 0.0)

## Called for every actual applied segment, independent of pose sampling.
func record_snow(seconds: float, wheel: int, stamp: PackedInt32Array, removed: float, speed: float) -> void:
    if not take or not take.dynamic_snow or completed or seconds > Take.MAX_SECONDS:
        return
    var row := Take.Journal.encode(wheel,stamp,removed,speed)
    if row.is_empty() or take.snow_events.size()/Take.Journal.TIMED_ROW >= Take.Journal.MAX_STAMPS:
        take.error = "Snow contact timeline exceeds recording limits."
        return
    var offset := take.snow_events.size()
    take.snow_events.resize(offset+4)
    take.snow_events.encode_u32(offset,roundi(seconds*1000000.0))
    take.snow_events.append_array(row)

func tick(race, gas: float, brake: float, hand: float, info: Dictionary, collision: Dictionary) -> void:
    if not take or completed or not take.error.is_empty():
        return
    if not race.race_started:
        # The car can wait before the run clock starts while its pop-ups open
        # and wind moves. Keep the first visual sample at that actual start.
        _refresh_waiting_visuals(race)
        return
    var t: float = race.time_elapsed
    if t > Take.MAX_SECONDS + 0.00001 or take.count() >= Take.MAX_FRAMES:
        take.meta["truncated"] = true
        if race.finished:
            _complete()
        return
    var emitting: bool = not race.tyre_smoke.is_empty() and race.tyre_smoke[0].emitting
    if emitting != smoke_on:
        pending_smoke.append(t)
        smoke_on = emitting
    var wheel_angle: float = race.car_root.rolling_wheels[0].rotation.x
    spin += angle_difference(last_wheel_angle, wheel_angle)
    last_wheel_angle = wheel_angle
    if not race.rear_wheels.is_empty():
        var rear: float = race.rear_wheels[0].rotation.x
        rear_spin += angle_difference(last_rear,rear)
        last_rear = rear
    if previous_position.distance_to(race.car_root.position) > maxf(1.0, race.model.speed_mps()*race.get_physics_process_delta_time()*2.0):
        cut_pending = true
    previous_position = race.car_root.position
    if race.wall_collision_count != hit_count:
        take.impacts.append_array(PackedFloat32Array([t, collision.get("impact_speed",0.0)]))
        hit_count = race.wall_collision_count
    var left: Vector2 = race.skid_node.last_left
    if left.is_finite() and left != previous_left:
        var right: Vector2 = race.skid_node.last_right
        take.marks.append_array(PackedFloat32Array([t, float(not previous_left.is_finite() or cut_pending),
            info.index, left.x,left.y,right.x,right.y]))
    previous_left = left
    if t + 0.000001 >= float(next_frame) / Take.HZ or race.finished:
        var slide := 0.0
        if collision.hit:
            slide = race.model.velocity.slide(Vector2(collision.normal)).length()
        _frame(race, t, gas, brake, hand, info.progress, slide)
        next_frame = floori((t+0.000001)*Take.HZ)+1
    if race.finished:
        _complete()

func snapshot() -> Take:
    if not take or take.count() < 2 or not take.error.is_empty():
        return null
    var copy := Take.new()
    copy.meta = take.meta.duplicate(true)
    # Give the viewer its own arrays so resuming the recorder cannot extend the clip.
    copy.frames = take.frames.duplicate()
    copy.visuals = take.visuals.duplicate()
    copy.smoke_edges = take.smoke_edges.duplicate()
    copy.rear_spin = take.rear_spin.duplicate()
    copy.dynamic_snow = take.dynamic_snow
    var end := copy.duration()
    if copy.dynamic_snow:
        var journal = load("res://scripts/winter/snow_journal.gd")
        var count: int = journal.upper(take.snow_events,roundi(end*1000000.0)+32)
        copy.snow_events = take.snow_events.slice(0,count*journal.TIMED_ROW)
    copy.marks = take.marks.slice(0,Take.upper(take.marks,Take.MARK_WIDTH,end)*Take.MARK_WIDTH)
    copy.impacts = take.impacts.slice(0,Take.upper(take.impacts,2,end)*2)
    return copy if copy.validate() else null

func _complete() -> void:
    completed = true
    if Store.save(take, true).is_empty():
        storage_notice = Store.last_error
    elif Dev.get_value("developer","auto_save_replays",false) and Store.save(take).is_empty():
        storage_notice = Store.last_error

func _refresh_waiting_visuals(race) -> void:
    if take.count() != 1 or take.visuals.size() != Take.VISUAL_WIDTH:
        return
    var lamps: Dictionary = race.lamps.get_replay_state()
    var atmosphere: Dictionary = race.race_environment.atmosphere_state()
    take.frames[Take.FLAGS] = (int(take.frames[Take.FLAGS]) & ~Take.REVERSE) \
        | (Take.REVERSE if bool(lamps.get("reverse",false)) else 0)
    take.frames[Take.LAMPS] = int(lamps.lamp_bits)
    take.visuals[Take.PHASE] = float(atmosphere.get("phase_seconds",0.0))
    take.visuals[Take.POPUP] = float(lamps.get("popup_open",1.0))
    take.visuals[Take.PRESET] = float(race.time_of_day)
    take.visuals[Take.CLOUDS] = float(atmosphere.get("clouds",true))
    take.meta.preset = race.time_of_day
    if race.snow_drive != null:
        take.meta["snow_phase"] = race.snow_phase
    if not atmosphere.is_empty():
        take.meta["atmosphere"] = atmosphere

func _frame(race, seconds: float, gas: float, brake: float, hand: float, progress: float, slide: float) -> void:
    take.smoke_edges.append_array(pending_smoke)
    pending_smoke.clear()
    var pos: Vector3 = race.car_root.position
    var q: Quaternion = race.car_root.quaternion
    var flags := Take.CUT if cut_pending else 0
    var lamp_state: Dictionary = race.lamps.get_replay_state()
    if bool(lamp_state.get("reverse",false)):
        flags |= Take.REVERSE
    if not race.tyre_smoke.is_empty() and race.tyre_smoke[0].emitting:
        flags |= Take.SMOKE
    if race.snow_drive != null:
        take.rear_spin.append(rear_spin)
        flags |= roundi(race.powder*255.0) << Take.POWDER_SHIFT
        flags |= race.Season.Surface.dominant(race.snow_drive.contact) << Take.SURFACE_SHIFT
    if race.had_skid:
        flags |= Take.SKID
    take.frames.append_array(PackedFloat32Array([seconds,pos.x,pos.y,pos.z,q.x,q.y,q.z,q.w,
        race.car_root.front_wheels[0].rotation.y, spin, race.sfx.synth.rpm, gas, brake, hand,
        race.model.speed_kmh(), race.model.drift_angle, flags, int(lamp_state.lamp_bits),
        progress * race.track.length_metres, slide]))
    var atmosphere: Dictionary = race.race_environment.atmosphere_state()
    take.visuals.append_array(PackedFloat32Array([seconds,float(atmosphere.get("phase_seconds",seconds)),
        float(lamp_state.get("popup_open",1.0)),float(race.time_of_day),float(atmosphere.get("clouds",true))]))
    cut_pending = false
