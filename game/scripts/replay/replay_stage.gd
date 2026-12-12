extends Node3D
const Take = preload("replay_take.gd")
const Store = preload("replay_store.gd")
const Director = preload("replay_director.gd")
const Effects = preload("replay_effects.gd")
const Cars = preload("res://scripts/vehicles/car_catalog.gd")
const Lamps = preload("res://scripts/lighting/car_lamps.gd")
const Lighting = preload("res://scripts/lighting/race_environment.gd")
const Audio = preload("res://scripts/audio/drive_audio.gd")
const Track = preload("res://scripts/world/drift_track.gd")
var take: Take
var track: NitroDriftTrack
var car: Node3D
const Ground = preload("res://scripts/vehicles/wheel_ground_contact.gd")
var ground: Ground
var variant := ""
var recorded_spin_radius := 1.0
var camera := Camera3D.new()
var director := Director.new()
var effects := Effects.new()
var audio := Audio.new()
var lamps := Lamps.new()
var environment := Lighting.new()
var photo_lens := preload("replay_photo_lens.gd").new()
var _lighting_preset := -1
var row := PackedFloat32Array()
var impact_cursor := 0
var reversed := false
var _borrowed_environment := false
var _saved_atmosphere: Dictionary = {}
var _saved_snow: Dictionary = {}

static func availability(data: Take) -> String:
    if not data or not data.error.is_empty():
        return data.error if data else "Recording unavailable."
    if not Store.track_matches(data.meta):
        return "The recorded track is missing or its layout has changed."
    return ""

static func recorded_model_matches(data: Take) -> bool:
    var info := Cars.info(data.meta.car)
    var path: String = info.get("factory_model",info.profile) if data.meta.car_kind == "factory" else info.profile
    return FileAccess.get_sha256(path) == data.meta.car_sha256

func setup(data: Take, existing_track: NitroDriftTrack = null, existing_lighting = null) -> void:
    take = data
    var winter: bool = take.meta.get("conditions",{}).get("season","SUMMER") == "WINTER"
    track = existing_track
    if not track:
        var is_park: bool = take.meta.track_path == preload("res://scripts/park/park_layout.gd").TRACK_PATH
        track = NitroParkTrack.new() if is_park else Track.new()
        track.winter_lanes = winter
        if winter:
            environment.winter = Lighting.WinterWorld.new()
            environment.winter.legacy_snow = not data.dynamic_snow
        track.track_data_path = take.meta.track_path
        add_child(track)
        environment.bind(track)
    else:
        environment = existing_lighting
        _borrowed_environment = true
        _saved_atmosphere = environment.atmosphere_state()
        if data.dynamic_snow:
            _saved_snow = environment.winter.snow_map.snapshot(true)
            environment.winter.snow_map.reset()
    _install_car(take.meta.car)
    recorded_spin_radius = float(take.meta.get("spin_radius",_signed_radius(0)))
    add_child(effects)
    effects.setup(track,take,environment)
    camera.far = 1100.0
    add_child(camera)
    camera.make_current()
    director.setup(camera,track,take)
    audio.auto_activate = false
    add_child(audio)
    audio.configure_engine(Cars.engine(variant))
    audio.pause_audio(true)
    display(0.0,true)

func _install_car(id: String) -> void:
    if car:
        car.free()
    variant = id
    car = _recorded_car() if id == take.meta.car else Cars.make(id)
    add_child(car)
    car.scale = Vector3.ONE * clampf(float(take.meta.scale), 0.5, 2.0)
    ground = Ground.new()
    ground.bind(car)
    lamps = Lamps.new()
    lamps.setup(car, variant)

func _recorded_car() -> Node3D:
    match take.meta.car_kind:
        "factory":
            var model := Cars.factory_model(variant)
            var profile: Dictionary = {"model":model.model} if not model.is_empty() else Cars.profile(variant)
            var cosmetic := Cars.COSMETICS.sanitize(take.meta.cosmetics, Cars.cosmetic_profile(variant))
            if not Cars.COSMETICS.supported(Cars.cosmetic_profile(variant)):
                cosmetic = model.get("look",{})
            var made: NitroGlbCar = Cars.FACTORY_CAR.new().setup(variant,profile,Cars.visual_choice(variant,cosmetic))
            var setup: Variant = take.meta.get("ref_lab_setup", {})
            if preload("res://scripts/track_intel/reference/nti_vehicle_setup.gd").valid_snapshot(setup):
                var saved: Dictionary = setup.get("stance", {})
                if not saved.is_empty():
                    made.ref_lab_stance = preload("res://scripts/track_intel/reference/nti_ref_stance.gd").sanitize(saved, profile.get("model", {}))
            return made
        "coupe":
            return Cars.COUPE.new()
        "lada":
            var lada := Cars.LADA.new()
            lada.paint_variant = variant
            return lada
    return null

func _signed_radius(i: int) -> float:
    # Procedural wheel meshes and the factory GLBs use opposite spin signs.
    return ground.radii[i] if car is NitroGlbCar else -ground.radii[i]

func cycle_car(seconds: float) -> void:
    var active := audio.is_active()
    audio.deactivate()
    _install_car(Cars.ORDER[(Cars.ORDER.find(variant) + 1) % Cars.ORDER.size()])
    # Profiles can omit optional synth fields. Start them at the same defaults
    # as a fresh live car, and keep the existing player and mixer allocation.
    audio.synth = NitroEngineSynth.new()
    audio.configure_engine(Cars.engine(variant))
    effects.smoke_at(seconds, ground, true)
    _pose(take.sample(seconds),seconds)
    _lamps(seconds)
    audio.synth.rpm = row[Take.RPM]
    if active:
        audio.activate()

func _pose(pose: PackedFloat32Array, seconds: float) -> void:
    row = pose
    car.position = Take.position_of(row)
    car.quaternion = Take.rotation_of(row)
    if car is NitroGlbCar and not car.ref_lab_stance.is_empty():
        car.show_ref_lab_steer(-row[Take.STEER])
    else:
        for wheel in car.front_wheels:
            wheel.rotation.y = row[Take.STEER]
    var rear_spin := take.rear_angle(seconds,row[Take.SPIN])
    for i in ground.wheels.size():
        var angle := rear_spin if ground.wheels[i] in ground.rear else row[Take.SPIN]
        ground.wheels[i].rotation.x = angle * recorded_spin_radius / _signed_radius(i)
    if not track is NitroParkTrack:
        ground.fit(track)

func _lamps(seconds: float) -> void:
    reversed = (int(row[Take.FLAGS]) & Take.REVERSE) != 0
    var visual := take.visual_state(seconds)
    if photo_lens.time_override >= 0:
        visual.preset = photo_lens.time_override
    var popup := float(visual.popup_open)
    if popup < 0.0:
        # Version-1 recordings predate A86 pop-up snapshots.
        popup = 1.0 if (int(row[Take.LAMPS]) & Lamps.POSITION) != 0 else 0.0
    lamps.set_reflection(Lighting.reflection(int(visual.preset)))
    lamps.set_replay_state(int(row[Take.LAMPS]),reversed,popup)
    _lighting_preset = int(visual.preset)
    environment.apply(_lighting_preset,(lamps.bits & Lamps.POSITION) != 0)
    environment.restore_atmosphere_state(visual,true)

func display(seconds: float, seek := false, dt := 0.0) -> void:
    effects.display(seconds, seek, ground)
    _pose(take.sample(seconds),seconds)
    _lamps(seconds)
    if seek:
        impact_cursor = Take.upper(take.impacts,2,seconds)
        audio.deactivate()
        audio.reset()
        audio.pause_audio(true)
    if dt > 0:
        audio.drive_tick(row[Take.SPEED],row[Take.DRIFT],row[Take.GAS],row[Take.HANDBRAKE],false,dt)
        audio.wall_contact(row[Take.SCRAPE])
        while impact_cursor*2 < take.impacts.size() and take.impacts[impact_cursor*2] <= seconds:
            audio.wall_event(take.impacts[impact_cursor*2+1])
            impact_cursor += 1
    audio.synth.rpm = row[Take.RPM]
    director.frame(seconds,row)
    photo_lens.apply(camera,_lighting_preset)
    fit_camera_shadows()
    refresh_snow_view()

func refresh_photo(seconds: float) -> void:
    _lamps(seconds)
    photo_lens.apply(camera,_lighting_preset)
    fit_camera_shadows()
    refresh_snow_view()

func fit_camera_shadows() -> void:
    var view := get_viewport().get_visible_rect().size
    var ortho := camera.projection == Camera3D.PROJECTION_ORTHOGONAL
    environment.fit_shadows(camera,view.aspect(),96.0 if ortho else 83.5,81.0 if ortho else 0.0)

## A world-fixed photo camera can still be watching an old corner while
## the car is elsewhere. Stream tiles at its actual target in that case.
func refresh_snow_view(editing := false) -> void:
    if not take.dynamic_snow:
        return
    var focus := car.position
    if editing:
        focus = director.pivot
    elif director.mode == Director.CUSTOM and not director.relative:
        focus = camera.global_position-camera.global_basis.z*director.distance
    environment.winter.update_snow_view(focus,environment.snow_quality())

func car_pose() -> Transform3D:
    return Transform3D(Basis(car.quaternion),car.position)

func release_environment() -> void:
    if _borrowed_environment:
        environment.restore_atmosphere_state(_saved_atmosphere)
        if not _saved_snow.is_empty():
            environment.winter.snow_map.restore(_saved_snow)
            environment.winter.update_snow_view(car.position,environment.snow_quality())
            _saved_snow.clear()
        _borrowed_environment = false

func _exit_tree() -> void:
    release_environment()
