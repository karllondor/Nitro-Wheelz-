extends SceneTree
## Run in a disposable XDG_DATA_HOME. This test exercises real save files.
const Season = preload("res://scripts/winter/season.gd")
const S = Season.Surface
const SnowDrive = preload("res://scripts/winter/surface_drive.gd")
const Drive = preload("res://scripts/driving/drive_model.gd")
const Cars = preload("res://scripts/vehicles/car_catalog.gd")
const Race = preload("res://scenes/race.tscn")
const Stage = preload("res://scripts/replay/replay_stage.gd")
const Store = preload("res://scripts/replay/replay_store.gd")
const Results = preload("res://scripts/ui/race_results.gd")
const Protocol = preload("res://scripts/net/net_protocol.gd")
const Pad = preload("res://scripts/park/park_layout.gd")
const DT := 1.0/240.0
var failures := 0

func _initialize() -> void:
    call_deferred("run")

func check(value: bool, why: String) -> void:
    if not value:
        failures += 1
        push_error(why)

func new_model(car: String, profile: int):
    var m = Drive.new() if profile < 0 else SnowDrive.new()
    Cars.configure_model(m,car)
    if profile >= 0:
        var weights := Vector4.ZERO
        weights[profile] = 1
        m.set_contact(weights)
    return m

func bench(car: String, profile: int) -> Dictionary:
    var m = new_model(car,profile)
    m.velocity = m.forward()*20.0
    var ticks := 0
    while m.speed_mps() > 0.5 and ticks < 2000:
        m.step(DT,0,0,1,0)
        ticks += 1
    var stop: float = m.position.length()
    m.reset(Vector2.ZERO,0)
    m.velocity = m.forward()*15.0
    var entry := -1
    var peak := 0.0
    var recovery := -1
    var counter_angle := 0.0
    for i in 1800:
        var held := i < 264
        m.step(DT,0.77 if held else (-0.20 if i < 370 else 0.0),0.91 if held else 0.0,0.0,0.0)
        var angle := absf(m.drift_angle)
        if held:
            peak = maxf(peak,angle)
            if entry < 0 and angle >= 10:
                entry = i
        elif i == 369:
            counter_angle = angle
        elif i > 370 and recovery < 0 and angle < 5.0 and m.rear_traction > 0.95:
            recovery = i-264
    return {"stop_m":stop,"entry_s":entry*DT,"peak_deg":peak,"after_counter_deg":counter_angle,
        "recovery_s":recovery*DT}

func run() -> void:
    if FileAccess.file_exists(Season.PATH) or FileAccess.file_exists(Results.STORAGE):
        printerr("Requires a fresh disposable user directory")
        quit(1)
        return
    check(Season.selected() == Season.Id.SUMMER,"Legacy settings default to summer")
    # Two explicit recovery positions can be closer in time than the duplicate
    # flag interval. An equally large unflagged jump must still be rejected.
    var tandem := preload("res://scripts/net/net_race.gd").new()
    tandem.session = preload("res://scripts/net/net_session.gd").new()
    tandem.session.track_path = Pad.TRACK_PATH
    var packet := {"flags":4,"ms":100,"recv_ms":100,"x":0.0,"z":0.0,"heading":0.0,"vx":0.0,"vz":0.0,"score":0}
    tandem._on_snapshot(packet.duplicate())
    packet.merge({"ms":150,"recv_ms":150,"x":90.0},true)
    tandem._on_snapshot(packet.duplicate())
    check(tandem.remote_view.buf.back().x == 90.0 and tandem.dropped_jumps == 0,"Park renders two distinct rapid recoveries")
    packet.merge({"ms":200,"recv_ms":200,"x":220.0,"flags":0},true)
    tandem._on_snapshot(packet)
    check(tandem.remote_view.buf.back().x == 90.0 and tandem.dropped_jumps == 1,"Unflagged teleport is dropped")
    tandem.session.free()
    tandem.free()
    for car in ["red","e30","blue"]:
        var dry := bench(car,-1)
        for profile in 4:
            var result := bench(car,profile)
            print("HANDLING ",car," ",S.NAMES[profile]," ",JSON.stringify(result))
            check(result == bench(car,profile),"Repeatable input trace "+car)
            if profile == 0:
                check(result == dry,"Exact dry car baseline "+car)
            else:
                check(result.stop_m > dry.stop_m*1.3,"Winter braking "+car)
                check(result.entry_s < dry.entry_s and result.recovery_s > dry.recovery_s,"Easier entry and slower recovery "+car)
    for i in 5000:
        var p := Vector2(i*0.083-180.0,sin(i*0.001)*120)
        var a := S.weights(p,S.park_lane(p))
        var next := p+Vector2(0.05,0.0)
        var b := S.weights(next,S.park_lane(next))
        check(a[a.min_axis_index()] >= -0.00001 and is_equal_approx(a.dot(Vector4.ONE),1.0),"Convex profile mix")
        check((a-b).length()<0.09,"Continuous contact over five centimetres")
    var gen = preload("res://scripts/world/track_generator.gd").generate(812345)
    check(bool(gen.get("ok",false)),"Seeded random track")
    Season.select(Season.Id.WINTER)
    for path in ["res://tracks/shin_kawa_full_circuit.json","res://tracks/driftwood_circuit.json",
            "res://tracks/event_workshop_29.json",str(gen.path)]:
        ProjectSettings.set_setting("nitro/selected_track",path)
        var sample = Race.instantiate()
        root.add_child(sample)
        check(sample.model is SnowDrive and sample.track.winter_lanes and sample.replay_recorder != null,"Global race entry "+path)
        var pavement: MeshInstance3D = sample.track.find_child("Single continuous driving surface",true,false)
        check(pavement != null and pavement.get_active_material(0).shader == sample.race_environment.winter.ROAD,"Visible winter road "+path)
        sample.free()
    check(Season.selected() == Season.Id.WINTER,"Winter preference readback")
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/benchmark_oval.json")
    var race = Race.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    race.set_process(false)
    check(race.snow_drive != null and race.tyre_smoke.is_empty(),"Normal race enters winter physics and powder")
    var rec = race.replay_recorder
    Input.action_press("throttle",1)
    for i in 540:
        if i == 240:
            Input.action_press("steer_right",0.8)
        race._physics_process(1.0/120)
    Input.action_release("throttle")
    Input.action_release("steer_right")
    race.time_elapsed += 1.0/120
    race.finished = true
    rec.tick(race,0,1,0,race.track.sample_info(race.model.position),{"hit":false})
    race._show_results()
    check(not FileAccess.file_exists(Results.STORAGE),"Winter finish never creates summer history")
    var take = Store.read(Store.LAST)
    check(take != null and take.meta.conditions.season == "WINTER","Winter replay cold read")
    if take != null:
        var stage = Stage.new()
        root.add_child(stage)
        stage.setup(take)
        stage.display(2.6,true)
        var slot: int = stage.effects.snow.previous_slot
        stage.display(0.8,true)
        stage.display(2.6,true)
        check(stage.effects.snow.previous_slot == slot,"Seek rebuilds powder from bounded history")
        check(stage.effects.ribbons.chunks.size() <= stage.effects.ribbons.MAX_CHUNKS,"Replay ribbon budget")
        stage.free()
    # Seed a real legacy result then finish a winter judged event against it.
    Results.save_run("lab",40.0,100,0)
    var prior := FileAccess.get_sha256(Results.STORAGE)
    var result := Results.new()
    root.add_child(result)
    result.show_event("lab","Winter event",20,999999,func(): pass,func(): pass,{"winter_lab":true},{"mode":"pro"})
    check(prior == FileAccess.get_sha256(Results.STORAGE),"Winter event cannot change existing record bytes")
    result.free()
    race.free()
    ProjectSettings.set_setting("nitro/selected_track",Pad.TRACK_PATH)
    ProjectSettings.set_setting("nitro/park_mode","free")
    race = Race.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    Input.action_press("throttle",1.0)
    for i in 560:
        race._physics_process(1.0/120.0)
    Input.action_release("throttle")
    var first_count: int = race.replay_recorder.take.count()
    race._toggle_pause()
    race._watch_park_replay()
    var studio = race.get_node_or_null("ReplayStudio")
    if studio == null:
        push_error("Winter Park did not open its paused Replay Studio")
        quit(1)
        return
    studio._save()
    var parked_file: String = studio.saved_file
    studio._save()
    check(not parked_file.is_empty() and parked_file == studio.saved_file and race.replay_recorder.take.count() == first_count,
        "Explicit repeated save leaves the live Winter Park recorder intact")
    studio._close()
    await process_frame
    race._toggle_pause()
    var park_take = Store.read(Store.saved()[0])
    var park_stage = Stage.new()
    root.add_child(park_stage)
    park_stage.setup(park_take)
    park_stage.display(0.4,true)
    check(park_stage.track is NitroParkTrack and park_stage.effects.snow != null,"Stored Park clip restores the actual Park")
    park_stage.free()
    var world = race.race_environment.winter
    const Site = preload("res://scripts/park/park_site.gd")
    var under_roof := Site.CARGO_TUNNEL.get_center()
    var beyond_portal := under_roof + Vector2(0,Site.CARGO_TUNNEL.size.y)
    check(world.exposure(under_roof,1.0) == 0,"Park roof excludes flakes and snow on the road")
    check(world.exposure(beyond_portal,1.0) == 1 and world.exposure(under_roof,20) == 1,"Portal and above roof exposed")
    for tier in range(1,5):
        race.winter_fx.weather(race.car_root.position,1.5,tier)
        check(race.winter_fx.flakes.multimesh.visible_instance_count == race.WinterFX.FLAKES[tier],"Effective snow tier "+str(tier))
    var ms := Time.get_ticks_msec()
    var heap_start := OS.get_static_memory_usage()
    var heap_warm := 0
    var rings = race.skid_node
    var fx = race.winter_fx
    # 30 simulated minutes. Repeated laps of two rear contact trails on the pad.
    for i in 18000:
        if i%100 == 0:
            # Retired ribbon chunks are released by the normal scene frame.
            await process_frame
        if i == 8999:
            heap_warm = OS.get_static_memory_usage()
        var t := i/10.0
        var angle := t*0.42
        var p := Vector2(cos(angle),sin(angle))*18
        var normal := p.normalized()
        rings.sample_pair(race.track,true,0,p-normal,p+normal)
        fx.stamp(i,Transform3D(Basis.IDENTITY,Vector3(p.x,0,p.y)),0.8,26)
    await process_frame
    print("ALLOCATOR start=",heap_start," halfway=",heap_warm," end=",OS.get_static_memory_usage())
    print("ENDURANCE simulated_s=1800 samples=18000 chunks=",rings.chunks.size()," powder_instances=",fx.spray.multimesh.instance_count," elapsed_ms=",Time.get_ticks_msec()-ms)
    check(rings.chunks.size() == rings.MAX_CHUNKS and fx.spray.multimesh.instance_count == 40,"Endurance live buffer limits")
    race.free()
    Season.select(Season.Id.SUMMER)
    print("PASS: Winter LAB" if failures == 0 else "FAIL: Winter LAB "+str(failures))
    quit(int(failures > 0))
