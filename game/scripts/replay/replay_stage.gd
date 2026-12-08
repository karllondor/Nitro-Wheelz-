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
var rear_wheels: Array[Node3D] = []
var car: Node3D
var camera := Camera3D.new()
var director := Director.new()
var effects := Effects.new()
var audio := Audio.new()
var lamps := Lamps.new()
var environment := Lighting.new()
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
    var info := Cars.info(data.meta.car)
    var profile: String = info.get("factory_model",info.profile) if data.meta.car_kind == "factory" else info.profile
    if FileAccess.get_sha256(profile) != data.meta.car_sha256:
        return "The recorded car model has changed."
    return ""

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
    var variant: String = take.meta.car
    match take.meta.car_kind:
        "factory":
            var model := Cars.factory_model(variant)
            var profile: Dictionary = {"model":model.model} if not model.is_empty() else Cars.profile(variant)
            var cosmetic := Cars.COSMETICS.sanitize(take.meta.cosmetics, Cars.cosmetic_profile(variant))
            if not Cars.COSMETICS.supported(Cars.cosmetic_profile(variant)):
                cosmetic = model.get("look",{})
            car = Cars.FACTORY_CAR.new().setup(variant,profile,Cars.visual_choice(variant,cosmetic))
        "coupe":
            car = Cars.COUPE.new()
        "lada":
            car = Cars.LADA.new()
            car.paint_variant = variant
    add_child(car)
    car.scale = Vector3.ONE*clampf(float(take.meta.get("scale",1.15)),0.5,2.0)
    if winter:
        rear_wheels = preload("res://scripts/winter/surface.gd").rear_wheels(car)
    lamps.setup(car,variant)
    lamps.set_reflection(Lighting.reflection(take.meta.preset))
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

func display(seconds: float, seek := false, dt := 0.0) -> void:
    row = take.sample(seconds)
    car.position = Take.position_of(row)
    car.quaternion = Take.rotation_of(row)
    for wheel in car.front_wheels:
        wheel.rotation.y = row[Take.STEER]
    for wheel in car.rolling_wheels:
        wheel.rotation.x = row[Take.SPIN]
    if not rear_wheels.is_empty():
        var rear := take.rear_angle(seconds,row[Take.SPIN])
        for wheel in rear_wheels:
            wheel.rotation.x = rear
    reversed = (int(row[Take.FLAGS]) & Take.REVERSE) != 0
    var visual := take.visual_state(seconds)
    var popup := float(visual.popup_open)
    if popup < 0.0:
        # Version-1 recordings predate A86 pop-up snapshots.
        popup = 1.0 if (int(row[Take.LAMPS]) & Lamps.POSITION) != 0 else 0.0
    lamps.set_reflection(Lighting.reflection(int(visual.preset)))
    lamps.set_replay_state(int(row[Take.LAMPS]),reversed,popup)
    environment.apply(int(visual.preset),(lamps.bits & Lamps.POSITION) != 0)
    environment.restore_atmosphere_state(visual,true)
    director.frame(seconds,row)
    effects.display(seconds,seek)
    refresh_snow_view()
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
