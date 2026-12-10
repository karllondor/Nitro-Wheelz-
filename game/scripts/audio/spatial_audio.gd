extends Node
## SPATIAL AUDIO 3.0: the car's layers as positional sources, heard from the active camera.
##
## One engine synthesis (engine_voice.gd stems) feeds six light AudioStreamPlayer3D emitters that follow the car:
## ENGINE (block, mechanics, starter), EXHAUST (tip, directional), INTAKE / TURBO, TYRES FRONT / REAR (one squeal
## signal split between the axles by slip: there is no per-wheel telemetry) and COLLISION (moves to the contact).
## Every emitter gets the same number of frames from the same block, so the layers stay sample-aligned. A shared
## bus with a hard limiter replaces the per-voice soft knee. The listener follows the current Camera3D; for the
## orthographic top-down camera it sits above the view centre at a height set by the zoom. Doppler is optional
## (off by default): one pitch for the whole car from the radial speed, reset on camera cuts and teleports.
## The node never restarts the synth: a camera change only moves the listener.
const Voice = preload("res://scripts/audio/engine_voice.gd")
const EMITTERS_PATH := "res://cars/audio_emitters.json"
const BUS := "Car 3D"
const RATE := 22050
const BUFFER_S := 0.30
enum Emitter { ENGINE, EXHAUST, INTAKE, TYRES_FRONT, TYRES_REAR, COLLISION }
const EMITTER_NAMES := ["ENGINE", "EXHAUST", "INTAKE", "TYRES F", "TYRES R", "COLLISION"]
const EMITTER_LAYER := [Voice.Stem.ENGINE, Voice.Stem.EXHAUST, Voice.Stem.INTAKE, Voice.Stem.TYRES, Voice.Stem.TYRES,
        Voice.Stem.COLLISION]
## Distance law: the inverse distance from UNIT_SIZE (about the chase camera's distance) with a near-field cap.
const UNIT_SIZE := 12.0
const MAX_DB := 6.0
## Spatial bus level against the LEGACY player (-8 dB). A fixed calibration: the level at the CHASE
## camera, measured once against LEGACY (docs/dev/handoffs/issue-135-spatial-audio.md); never adjusted at run time,
## so real distance differences stay audible.
const CALIBRATION_DB := 5.3   # KAIJU STOCK, 70 km/h gas 0.55, music off: SPATIAL CHASE at 0 dB -22.1 LUFS vs LEGACY -16.7 LUFS (rounded)
const LEGACY_DB := -8.0
const SILENT_DB := -80.0
const FADE_S := 0.12
const MIX_MIN_DB := -24.0
const MIX_MAX_DB := 6.0
const SOUND_MPS := 343.0

## Developer mixer (per Stem layer): kept for the session, the race and the Replay Studio.
static var mix_db := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
static var muted := [false, false, false, false, false]
static var soloed := [false, false, false, false, false]
static var doppler := false

var players: Array[AudioStreamPlayer3D] = []
var playbacks: Array[AudioStreamGeneratorPlayback] = []
var listener: AudioListener3D
var target: Node3D
var profile_key := ""
var source := "DEFAULT"
var local: Array[Vector3] = []
var exhaust_dir := Vector3(0.0, -0.15, 1.0)
var running := false
var fade := 0.0
var fade_target := 0.0
var tyre_rear := 0.8
var pitch := 1.0
var listener_mode := "CAMERA"
var _contact := Vector3(0.0, 0.5, 0.0)
var _zero := {}
var _camera: Camera3D
var _last_listener := Vector3.ZERO
var _last_car := Vector3.ZERO
var _v_listener := Vector3.ZERO
var _v_car := Vector3.ZERO
var _tracked := false
var _cuts := 0
var ring_frames := 0  # real ring capacity (the generator rounds the buffer up)
var _pushed := 0      # frames pushed since start() (started(): has the mixer taken any?)

func _ready() -> void:
    name = "Spatial car audio"
    var bus := ensure_bus()
    for e in EMITTER_NAMES.size():
        var p := AudioStreamPlayer3D.new()
        p.name = "Emitter " + EMITTER_NAMES[e]
        var gen := AudioStreamGenerator.new()
        gen.mix_rate = RATE
        gen.buffer_length = BUFFER_S
        p.stream = gen
        p.bus = bus
        p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
        p.unit_size = UNIT_SIZE
        p.max_db = MAX_DB
        p.max_distance = 600.0
        p.panning_strength = 1.6
        # Air absorption with distance.
        p.attenuation_filter_cutoff_hz = 6500.0
        p.attenuation_filter_db = -18.0
        p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
        p.volume_db = SILENT_DB
        match e:
            Emitter.EXHAUST:
                # The tip radiates along its axis: off-axis the highs drop (the bass is not directional).
                p.emission_angle_enabled = true
                p.emission_angle_degrees = 65.0
                p.emission_angle_filter_attenuation_db = -10.0
            Emitter.ENGINE:
                # Bonnet and bulkhead: the block radiates up and forward; moderate damping elsewhere.
                p.emission_angle_enabled = true
                p.emission_angle_degrees = 75.0
                p.emission_angle_filter_attenuation_db = -7.0
            Emitter.INTAKE:
                p.emission_angle_enabled = true
                p.emission_angle_degrees = 80.0
                p.emission_angle_filter_attenuation_db = -6.0
        p.top_level = true
        add_child(p)
        players.append(p)
        local.append(Vector3.ZERO)
    listener = AudioListener3D.new()
    listener.name = "Camera listener"
    listener.top_level = true
    add_child(listener)
    set_process(false)

func _exit_tree() -> void:
    stop()
    if listener != null and listener.is_current():
        listener.clear_current()

## The car-audio bus: sends to Master, one hard limiter for all layers (headroom for the +6 dB mixer).
static func ensure_bus() -> String:
    var index := AudioServer.get_bus_index(BUS)
    if index < 0:
        AudioServer.add_bus()
        index = AudioServer.bus_count - 1
        AudioServer.set_bus_name(index, BUS)
        AudioServer.set_bus_send(index, "Master")
        var limiter := AudioEffectHardLimiter.new()
        limiter.ceiling_db = -0.3
        AudioServer.add_bus_effect(index, limiter)
    return BUS

static func emitter_table() -> Dictionary:
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(EMITTERS_PATH))
    return data if data is Dictionary else {}

## Follow a car node (race car_root or the replay car). Called again on a car swap: the same emitters move to
## the new car (nothing is left behind). Positions: model sockets first, then the car data, then a generic car.
func set_target(node: Node3D, key: String) -> void:
    target = node
    profile_key = key
    var table := emitter_table()
    var cars: Dictionary = table.get("cars", {})
    var entry: Dictionary = cars.get(key, table.get("default", {}))
    source = "CAR DATA" if cars.has(key) else "DEFAULT"
    local[Emitter.ENGINE] = _vec(entry.get("engine", [0, 0.62, -1.0]))
    local[Emitter.INTAKE] = _vec(entry.get("intake", [0, 0.75, -1.4]))
    var ex: Dictionary = entry.get("exhaust", {})
    local[Emitter.EXHAUST] = _vec(ex.get("fallback", [-0.45, 0.28, 2.05]))
    exhaust_dir = _vec(ex.get("dir", [0, -0.15, 1.0])).normalized()
    var tyres: Dictionary = entry.get("tyres", {})
    var y := float(tyres.get("y", 0.15))
    local[Emitter.TYRES_FRONT] = Vector3(0, y, float(tyres.get("front_z", -1.25)))
    local[Emitter.TYRES_REAR] = Vector3(0, y, float(tyres.get("rear_z", 1.2)))
    local[Emitter.COLLISION] = Vector3(0, 0.5, 0)
    if is_instance_valid(node):
        var socket := str(ex.get("socket", ""))
        var at: Variant = _socket(node, socket)
        if at != null:
            local[Emitter.EXHAUST] = at
            source += " + SOCKET " + socket
        var wheels: Array = tyres.get("sockets", [])
        if wheels.size() == 4:
            var w := []
            for n in wheels:
                w.append(_socket(node, str(n)))
            if not w.has(null):
                local[Emitter.TYRES_FRONT] = Vector3(0, y, (w[0].z + w[1].z) * 0.5)
                local[Emitter.TYRES_REAR] = Vector3(0, y, (w[2].z + w[3].z) * 0.5)
    _tracked = false

static func _vec(a: Variant) -> Vector3:
    return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and a.size() == 3 else Vector3.ZERO

## A socket's position in the car's own model space (unscaled, like the data), or null.
static func _socket(node: Node3D, socket: String) -> Variant:
    if socket.is_empty():
        return null
    var n := node.find_child(socket, true, false) as Node3D
    if n == null:
        return null
    var rel := node.global_transform.affine_inverse() * n.global_transform.origin
    return rel

## Body contact (race: drift_track's wall normal, "outward": from the track, so from the car, towards the wall).
## The collision emitter moves to the side of the body that touches. Zero: the car's centre (Replay Studio has no
## contact normal).
func set_contact(toward_wall_world: Vector3) -> void:
    if not is_instance_valid(target) or toward_wall_world.length() < 0.01:
        _contact = Vector3(0, 0.5, 0)
        return
    var d := (target.global_transform.basis.orthonormalized().inverse() * toward_wall_world)
    d.y = 0.0
    d = d.normalized()
    var hw := 0.9
    var hl := 2.1
    var t := minf(hw / maxf(absf(d.x), 1e-3), hl / maxf(absf(d.z), 1e-3))
    _contact = Vector3(d.x * t, 0.5, d.z * t)

## Share of the squeal at the rear axle (0..1). drive_audio sets it from the drift angle each tick.
func set_tyre_split(rear: float) -> void:
    tyre_rear = clampf(rear, 0.0, 1.0)

func lead_playback() -> AudioStreamGeneratorPlayback:
    return playbacks[Emitter.EXHAUST] if playbacks.size() == players.size() else null

## Fresh rings on every emitter (same start: the layers stay aligned). lead_frames of silence first: the stereo
## player's queued audio, so both paths play the same sample at the same time (drive_audio crossfades in the
## samples: then `crossfade` starts at full volume). Otherwise a short fade in from silence.
func start(lead_frames := 0, crossfade := false) -> void:
    playbacks.clear()
    for p in players:
        p.stop()
        p.volume_db = SILENT_DB
        p.stream_paused = false
        p.play()
        playbacks.append(p.get_stream_playback() as AudioStreamGeneratorPlayback)
    ring_frames = playbacks[0].get_frames_available()
    _pushed = 0
    push_silence(lead_frames)
    running = true
    fade = 1.0 if crossfade else 0.0
    fade_target = 1.0
    listener.make_current()
    _tracked = false
    _update_listener(0.0)
    _update_emitters()
    set_process(true)

func stop() -> void:
    running = false
    fade = 0.0
    fade_target = 0.0
    for p in players:
        p.stop()
    playbacks.clear()
    if listener != null and listener.is_current():
        listener.clear_current()
    set_process(false)

func fade_out() -> void:
    fade_target = 0.0

## The emitters really play (a 3D player starts at the next physics tick): the mixer has asked the empty ring.
func started() -> bool:
    var pb := lead_playback()
    return pb != null and (pb.get_skips() > 0 or pb.get_frames_available() > ring_frames - _pushed)

func push_silence(frames: int) -> void:
    if frames <= 0 or playbacks.size() != players.size():
        return
    var lead := PackedVector2Array()
    lead.resize(frames)
    for pb in playbacks:
        pb.push_buffer(lead)
    _pushed += frames

## Audio queued in the rings (frames): the new path's leading silence on a switch.
func queued_frames() -> int:
    var pb := lead_playback()
    return 0 if pb == null else ring_frames - pb.get_frames_available()

func faded_out() -> bool:
    return fade <= 0.0 and fade_target <= 0.0

func pause(on: bool) -> void:
    for p in players:
        p.stream_paused = on

## One block of stems (frames * STEM_COUNT) into the six rings, gain ramping g0 -> g1 over the block (a crossfade).
## A silent layer is pushed as a cached zero block.
func push(stems: PackedFloat32Array, frames: int, active: int, g0 := 1.0, g1 := 1.0) -> void:
    if playbacks.size() != players.size():
        return
    _pushed += frames
    var have := stems.size() == frames * Voice.STEM_COUNT
    var zero: PackedVector2Array = _zero.get(frames, PackedVector2Array())
    if zero.size() != frames:
        zero.resize(frames)
        _zero[frames] = zero
    for e in players.size():
        var layer: int = EMITTER_LAYER[e]
        var pb := playbacks[e]
        if not have or (active & (1 << layer)) == 0 or (g0 <= 0.0 and g1 <= 0.0):
            pb.push_buffer(zero)
            continue
        var g := 1.0
        if e == Emitter.TYRES_REAR:
            g = sqrt(tyre_rear)
        elif e == Emitter.TYRES_FRONT:
            g = sqrt(1.0 - tyre_rear)
        var buf := PackedVector2Array()
        buf.resize(frames)
        var k := layer
        if g0 == 1.0 and g1 == 1.0:
            for i in frames:
                var v := stems[k] * g
                buf[i] = Vector2(v, v)
                k += Voice.STEM_COUNT
        else:
            var d := (g1 - g0) / maxf(1.0, float(frames))
            for i in frames:
                var v := stems[k] * g * (g0 + d * i)
                buf[i] = Vector2(v, v)
                k += Voice.STEM_COUNT
        pb.push_buffer(buf)

## Mixer level of a layer in dB after MUTE / SOLO (SILENT_DB when it is not heard).
static func layer_db(layer: int) -> float:
    var any_solo := soloed.has(true)
    if muted[layer] or (any_solo and not soloed[layer]):
        return SILENT_DB
    return clampf(mix_db[layer], MIX_MIN_DB, MIX_MAX_DB)

static func reset_mix() -> void:
    for i in 5:
        mix_db[i] = 0.0
        muted[i] = false
        soloed[i] = false

func _process(delta: float) -> void:
    if not running:
        return
    fade = move_toward(fade, fade_target, delta / FADE_S)
    _update_listener(delta)
    _update_emitters()
    var fade_db := linear_to_db(maxf(fade, 1e-4)) if fade < 1.0 else 0.0
    for e in players.size():
        var db := layer_db(EMITTER_LAYER[e])
        players[e].volume_db = SILENT_DB if db <= SILENT_DB else maxf(SILENT_DB, LEGACY_DB + CALIBRATION_DB + db + fade_db)
        players[e].pitch_scale = pitch

func _update_emitters() -> void:
    if not is_instance_valid(target):
        return
    var xf := target.global_transform
    for e in players.size():
        var at: Vector3 = _contact if e == Emitter.COLLISION else local[e]
        var pos := xf * at
        var basis := xf.basis.orthonormalized()
        var facing := Vector3.ZERO
        match e:
            Emitter.EXHAUST: facing = basis * exhaust_dir
            Emitter.ENGINE: facing = basis * Vector3(0, 0.8, -0.6)
            Emitter.INTAKE: facing = basis * Vector3(0, 0.3, -1.0)
        var b := Basis.IDENTITY
        if facing.length() > 0.01:
            # The emission cone opens along the node's -Z.
            var f := facing.normalized()
            var up := Vector3.UP if absf(f.dot(Vector3.UP)) < 0.95 else basis.z
            b = Basis.looking_at(f, up)
        players[e].global_transform = Transform3D(b, pos)

## The listener: the current camera; the orthographic top-down view puts it above the view centre at a height set
## by the zoom (a perspective camera that saw the same ground would be about that far away).
func _update_listener(delta: float) -> void:
    var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
    if cam == null:
        return
    var xf := cam.global_transform
    if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
        listener_mode = "TOP-DOWN %.0f m" % (cam.size * 0.25)
        var ground := xf.origin.y - 1000.0
        if is_instance_valid(target):
            ground = target.global_position.y
        var forward := -xf.basis.z
        var centre := xf.origin
        if absf(forward.y) > 0.05:
            centre = xf.origin + forward * ((ground - xf.origin.y) / forward.y)
        xf.origin = centre - forward * clampf(cam.size * 0.25, 8.0, 40.0)
    else:
        listener_mode = "CAMERA"
    listener.global_transform = xf
    # Doppler (optional): one pitch for the car from the radial speeds. A cut / teleport (camera changed, or a
    # jump no car or camera rig makes in one frame) resets the tracking: the pitch glides back, never jumps.
    var car := target.global_position if is_instance_valid(target) else xf.origin
    var cut := cam != _camera or not _tracked or delta <= 0.0
    if not cut and (xf.origin.distance_to(_last_listener) > maxf(6.0, 90.0 * delta) \
            or car.distance_to(_last_car) > maxf(6.0, 120.0 * delta)):
        cut = true
    if cut:
        _v_listener = Vector3.ZERO
        _v_car = Vector3.ZERO
        if _tracked and cam == _camera:
            _cuts += 1
        _camera = cam
        _tracked = true
    else:
        var k := minf(1.0, delta / 0.12)
        _v_listener = _v_listener.lerp((xf.origin - _last_listener) / delta, k)
        _v_car = _v_car.lerp((car - _last_car) / delta, k)
    _last_listener = xf.origin
    _last_car = car
    var want := 1.0
    if doppler:
        var dir := (car - xf.origin)
        if dir.length() > 0.5:
            dir = dir.normalized()
            want = clampf((SOUND_MPS + _v_listener.dot(dir)) / (SOUND_MPS + _v_car.dot(dir)), 0.85, 1.18)
    pitch = move_toward(pitch, want, maxf(delta, 0.0) * (0.6 if cut else 0.9))

func status() -> String:
    return "%s · %d emitters · listener %s%s" % [source, players.size(), listener_mode,
            ("  ·  DOPPLER %.3f" % pitch) if doppler else ""]
