extends SceneTree
## SPATIAL AUDIO 3.0 evidence capture (issue #135). Records Godot's real 3D mix with Movie Maker:
##   xvfb-run -a -s "-screen 0 640x360x24" godot --rendering-driver opengl3 --audio-driver Dummy --path game \
##     --resolution 320x180 --fixed-fps 30 --write-movie OUT/frame.png \
##     --script res://tests/spatial_capture.gd -- <variant> <voice> OUT [start]
## (Headless Movie Maker has no mixer; Xvfb + opengl3 is enough.) One stationary car model with the real
## NitroDriveAudio + comparison + spatial node, one camera placed per segment. The SAME engine operating point
## (drive_tick at a fixed speed / gas) is heard through LEGACY MIX and through SPATIAL 3D from nine cameras, then
## per-layer SOLO, LEGACY <-> SPATIAL switches and camera cuts under load, and a drift past a trackside camera with a
## following chase camera. Segment times are written to OUT/segments.json; tools/spatial_audio_evidence.py
## measures them.
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const AUDIO = preload("res://scripts/audio/drive_audio.gd")
const Spatial = preload("res://scripts/audio/spatial_audio.gd")
const FPS := 30
const SCALE := 1.15
const SEG := 60          # 2.0 s per steady segment
const CAMERAS := {
    # name: [position (m, car at the origin facing -z), look-at height]
    "CHASE": [Vector3(0, 7.5, 14.0), 0.6],
    "FRONT": [Vector3(0, 1.6, -9.0), 0.6],
    "REAR": [Vector3(0, 1.6, 9.0), 0.6],
    "LEFT": [Vector3(-9.0, 1.6, 0), 0.6],
    "RIGHT": [Vector3(9.0, 1.6, 0), 0.6],
    "TOP": [Vector3(0, 22.0, 0.01), 0.0],
    "HIGH": [Vector3(0, 18.0, 16.0), 0.6],
    "FAR": [Vector3(0, 3.0, 40.0), 0.6],
}
var stage: Node3D
var car: Node3D
var cam: Camera3D
var ortho: Camera3D
var audio: NitroDriveAudio
var frame := 0
var segments: Array = []
var out_dir := ""
var speed := 70.0
var gas := 0.55
var drift := 0.0
var live_start := false      # the race's throttle tracking (the live start of HYBRID / OPUS HYBRID)

func _initialize() -> void:
    call_deferred("_run")

func _seg(name: String, frames: int, extra: Dictionary = {}) -> void:
    var s := {"name": name, "start": float(frame) / FPS, "end": float(frame + frames) / FPS,
        "output": "SPATIAL" if audio.output == AUDIO.Output.SPATIAL else "LEGACY", "camera": get_root().get_viewport().get_camera_3d().name}
    s.merge(extra)
    segments.append(s)
    await _frames(frames / 2)
    # Mid-segment state: emitter volumes, the stereo player, the layers' own RMS in the last block.
    var vols := []
    if audio.spatial != null:
        for p in audio.spatial.players:
            vols.append([p.name, snappedf(p.volume_db, 0.1), p.playing])
    s["emitters"] = vols
    s["stereo_player"] = [snappedf(audio.synth_player.volume_db, 0.1), audio.synth_player.playing]
    var buses := {}
    for i in AudioServer.bus_count:
        buses[AudioServer.get_bus_name(i)] = snappedf(maxf(AudioServer.get_bus_peak_volume_left_db(i, 0), AudioServer.get_bus_peak_volume_right_db(i, 0)), 0.1)
    s["bus_peak_db"] = buses
    var others := []
    for n in get_root().find_children("*", "", true, false):
        if (n is AudioStreamPlayer or n is AudioStreamPlayer2D or n is AudioStreamPlayer3D) and n.playing:
            others.append("%s %s %.1f dB" % [n.get_path(), n.bus, n.volume_db])
    s["playing"] = others
    var st: PackedFloat32Array = audio.comparison.last_stems
    if st.size() > 0:
        var acc := [0.0, 0.0, 0.0, 0.0, 0.0]
        for i in st.size():
            acc[i % 5] += st[i] * st[i]
        for l in 5:
            acc[l] = snappedf(linear_to_db(sqrt(acc[l] / (st.size() / 5)) + 1e-9), 0.1)
        s["layer_dbfs"] = acc
    await _frames(frames - frames / 2)

func _frames(n: int) -> void:
    for i in n:
        if live_start:
            audio.comparison.track_throttle(gas, 1.0 / FPS)
        audio.drive_tick(speed, drift, gas, 0.0, false, 1.0 / FPS)
        await process_frame
        frame += 1

## START: SPATIAL from activation, the live start on the first throttle (voices with their own start), CRANK -> RUN
## heard from the chase camera, then idle from the front and the rear.
func _start_capture(variant: String, voice: String, key: String) -> void:
    AUDIO.preferred_output = AUDIO.Output.SPATIAL
    live_start = true
    audio.activate()
    speed = 0.0
    gas = 0.0
    await _seg("START OFF", 15)
    gas = 0.45
    await _seg("START KEY", 6, {"event": "first throttle"})
    gas = 0.0
    await _seg("START CRANK-RUN CHASE", 114)
    _place("FRONT")
    await _seg("START IDLE FRONT", 45, {"event": "camera cut"})
    _place("REAR")
    await _seg("START IDLE REAR", 45, {"event": "camera cut"})
    var info := {"variant": variant, "profile": key, "voice": voice, "fps": FPS, "segments": segments,
        "emitters": audio.spatial.source if audio.spatial != null else "", "mode": "start"}
    DirAccess.make_dir_recursive_absolute(out_dir)
    var f := FileAccess.open(out_dir.path_join("segments.json"), FileAccess.WRITE)
    f.store_string(JSON.stringify(info, "  "))
    f.close()
    AUDIO.preferred_output = AUDIO.Output.LEGACY
    print("CAPTURED %s %s start %d frames" % [variant, voice, frame])
    quit()

func _place(name: String) -> void:
    var c: Array = CAMERAS[name]
    cam.name = name
    var at := Vector3(0, float(c[1]), 0)
    var up := Vector3.UP if absf((at - c[0]).normalized().y) < 0.95 else Vector3(0, 0, -1)
    cam.look_at_from_position(c[0], at, up)
    cam.make_current()

func _run() -> void:
    var args := OS.get_cmdline_user_args()
    var variant: String = args[0] if args.size() > 0 else "a86_kaiju"
    var voice: String = args[1] if args.size() > 1 else "STOCK"
    out_dir = args[2] if args.size() > 2 else "user://spatial_capture"
    var start_only: bool = args.size() > 3 and args[3] == "start"
    CARS.select(variant)
    # Only the car: the game's background music (autoload) would sit under every measurement.
    var music := get_root().get_node_or_null("Music")
    if music != null:
        music.set_process(false)
        music.player.stop()
    Spatial.reset_mix()
    Spatial.doppler = false
    AUDIO.preferred_output = AUDIO.Output.LEGACY
    stage = Node3D.new()
    get_root().add_child(stage)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-50, 30, 0)
    stage.add_child(sun)
    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(200, 200)
    ground.mesh = plane
    stage.add_child(ground)
    car = CARS.make(variant)
    car.scale = Vector3.ONE * SCALE
    stage.add_child(car)
    cam = Camera3D.new()
    cam.fov = 60.0
    stage.add_child(cam)
    ortho = Camera3D.new()
    ortho.name = "TOP-DOWN ORTHO"
    ortho.projection = Camera3D.PROJECTION_ORTHOGONAL
    ortho.size = 80.0 * 0.9
    stage.add_child(ortho)
    ortho.look_at_from_position(Vector3(0, 60, 18), Vector3.ZERO, Vector3(0, 0, -1))
    _place("CHASE")
    var key := str(CARS.info(variant).profile).get_file().get_basename()
    audio = AUDIO.new()
    audio.auto_activate = false
    stage.add_child(audio)
    audio.configure_engine(CARS.engine(variant))
    audio.comparison = AUDIO.Comparison.new(audio.synth, CARS.engine(variant), key)
    audio.comparison.select(voice)
    audio.set_spatial_target(car, key)
    for i in 3:
        await process_frame
    if start_only:
        await _start_capture(variant, voice, key)
        return
    audio.activate()
    # Settle on the operating point (gear, revs, load) in LEGACY.
    await _frames(75)
    # A: the same engine, revs and load: LEGACY, then SPATIAL from every camera.
    await _seg("LEGACY", SEG)
    audio.set_output(AUDIO.Output.SPATIAL)
    await _frames(12)
    for name: String in CAMERAS:
        _place(name)
        await _seg("SPATIAL " + name, SEG)
    ortho.make_current()
    await _seg("SPATIAL TOP-DOWN ORTHO", SEG)
    # B: per-layer SOLO from the chase camera (the mixer's own SOLO).
    _place("CHASE")
    for layer in 3:
        Spatial.reset_mix()
        Spatial.soloed[layer] = true
        await _seg("SOLO " + ["ENGINE", "EXHAUST", "INTAKE"][layer] + " CHASE", 45)
    # Noise floor: SOLO on a layer that is silent at this operating point (no slip, no contact).
    Spatial.reset_mix()
    Spatial.soloed[3] = true
    await _seg("FLOOR (SOLO TYRES, no slip)", 45)
    Spatial.reset_mix()
    # Solo front / rear for the two directional layers (exhaust tip vs bonnet).
    for pair in [[0, "FRONT"], [0, "REAR"], [1, "FRONT"], [1, "REAR"], [2, "FRONT"], [2, "REAR"]]:
        Spatial.reset_mix()
        Spatial.soloed[pair[0]] = true
        _place(pair[1])
        await _seg("SOLO %s %s" % [["ENGINE", "EXHAUST", "INTAKE"][pair[0]], pair[1]], 45)
    Spatial.reset_mix()
    # C: continuity: LEGACY <-> SPATIAL and camera cuts under load (the synth is never restarted).
    _place("CHASE")
    await _seg("CONT SPATIAL", 30)
    audio.set_output(AUDIO.Output.LEGACY)
    await _seg("CONT LEGACY", 30, {"event": "to LEGACY"})
    audio.set_output(AUDIO.Output.SPATIAL)
    await _seg("CONT SPATIAL 2", 30, {"event": "to SPATIAL"})
    _place("FRONT")
    await _seg("CUT FRONT", 30, {"event": "camera cut"})
    _place("RIGHT")
    await _seg("CUT RIGHT", 30, {"event": "camera cut"})
    _place("CHASE")
    await _seg("CUT CHASE", 30, {"event": "camera cut"})
    # D: drift on a 22 m circle at 45 km/h, 30 deg slip: tyres alive, rear-biased.
    speed = 45.0
    gas = 0.8
    drift = 30.0
    var r := 22.0
    var w := (speed / 3.6) / r
    var t := 0.0
    var trackside := Vector3(r + 7.0, 1.5, 0.0)
    var drift_frames := 6 * FPS
    var seg_at := frame
    segments.append({"name": "DRIFT TRACKSIDE", "start": float(frame) / FPS, "end": float(frame + 3 * FPS) / FPS,
        "output": "SPATIAL", "camera": "TRACKSIDE"})
    segments.append({"name": "DRIFT CHASE", "start": float(frame + 3 * FPS) / FPS, "end": float(frame + drift_frames) / FPS,
        "output": "SPATIAL", "camera": "CHASE FOLLOW"})
    cam.name = "TRACKSIDE"
    for i in drift_frames:
        # Counter-clockwise circle, the body yawed 30 deg into the turn (a drift).
        var a := -PI * 0.5 + t * w
        var pos := Vector3(r * cos(a), 0, r * sin(a))
        var heading := Vector3(-sin(a), 0, cos(a))
        var body := heading.rotated(Vector3.UP, deg_to_rad(drift))
        car.global_transform = Transform3D(Basis.looking_at(body, Vector3.UP).scaled(Vector3.ONE * SCALE), pos)
        if frame - seg_at < 3 * FPS:
            cam.look_at_from_position(trackside, pos + Vector3(0, 0.6, 0), Vector3.UP)
        else:
            cam.name = "CHASE FOLLOW"
            cam.look_at_from_position(pos - heading * 13.0 + Vector3(0, 6.5, 0), pos + Vector3(0, 0.6, 0), Vector3.UP)
        audio.drive_tick(speed, drift, gas, 0.0, false, 1.0 / FPS)
        await process_frame
        frame += 1
        t += 1.0 / FPS
    var info := {"variant": variant, "profile": key, "voice": voice, "fps": FPS, "segments": segments,
        "emitters": audio.spatial.source if audio.spatial != null else "", "local": [],
        "perf": audio.perf.snapshot() if audio.perf != null else {}}
    if audio.spatial != null:
        for v in audio.spatial.local:
            info["local"].append([v.x, v.y, v.z])
    DirAccess.make_dir_recursive_absolute(out_dir)
    var f := FileAccess.open(out_dir.path_join("segments.json"), FileAccess.WRITE)
    f.store_string(JSON.stringify(info, "  "))
    f.close()
    print("CAPTURED %s %s %d frames" % [variant, voice, frame])
    quit()
