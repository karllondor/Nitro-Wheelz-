extends SceneTree
## Render-only LAB fixture, run with a disposable profile and OUT_DIR.
## FIXTURE is Park or an absolute path to the existing terrain-builder Touge.
## SCENARIO=motion uses ordinary input and physics. The default repeated-line
## scenario prescribes body motion between ticks to hold test geometry fixed.
const Race = preload("res://scenes/race.tscn")
const Season = preload("res://scripts/winter/season.gd")
const Dev = preload("res://scripts/dev_settings.gd")
const Park = preload("res://scripts/park/park_layout.gd")
const STEP := 1.0/120.0
const SPEED := 13.0
const CIRCLE_CENTRE := Vector2(29.0, 20.0)
const RADIUS := 9.0

var race
var camera: Camera3D
var folder: String
var is_park: bool
var report := {}
var stage_stats := {}
var resource_peaks := {}
var sample_origin := Vector3.INF
var sample_across := Vector3.RIGHT
var source_path: String
var dynamic_map
var bad := false
var clip_enabled := false

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    source_path = OS.get_environment("FIXTURE")
    if source_path.is_empty():
        source_path = Park.TRACK_PATH
    folder = OS.get_environment("OUT_DIR")
    if DisplayServer.get_name() == "headless" or folder.is_empty() or not FileAccess.file_exists(source_path):
        printerr("A native portrait display, an existing track and OUT_DIR are required.")
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(folder)
    seed(134)
    Season.select(Season.Id.WINTER)
    var requested := OS.get_environment("SNOW_QUALITY")
    Dev.set_render_quality(Dev.RENDER_QUALITY_NAMES.find(requested if requested in ["AUTO","LOW","MEDIUM","HIGH","ULTRA"] else "LOW"))
    ProjectSettings.set_setting("nitro/selected_track",source_path)
    ProjectSettings.set_setting("nitro/park_mode","free")
    ProjectSettings.set_setting("nitro/car_variant","red")
    race = Race.instantiate()
    root.add_child(race)
    current_scene = race
    race.set_physics_process(false)
    race.set_process(false)
    if race.winter_fx == null or not race.track.track_valid:
        push_error("Winter fixture did not initialize")
        quit(1)
        return
    is_park = race.park != null
    if "snow_map" in race.race_environment.winter:
        dynamic_map = race.race_environment.winter.snow_map
    camera = Camera3D.new()
    camera.fov = 58
    camera.near = 0.12
    race.add_child(camera)
    camera.make_current()
    for child in race.get_children():
        if child is CanvasLayer:
            child.hide()
    clip_enabled = OS.get_environment("CLIP") == "1"
    if clip_enabled:
        DirAccess.make_dir_recursive_absolute(folder.path_join("frames"))
    if OS.get_environment("SCENARIO") == "motion":
        await motion()
    else:
        await repeated_line()
    var description: Dictionary = race.race_environment.describe()
    report.merge({"engine":Engine.get_version_info().string,"track_id":race.track.track_id,
        "quality":description.resolved,"adapter":description.adapter,"size":str(root.size),
        "scenario":OS.get_environment("SCENARIO"),"dynamic":dynamic_map != null,
        "physics_hz":120,"telemetry":stage_stats,"peaks_observed":resource_peaks})
    var result := FileAccess.open(folder.path_join("metrics.json"), FileAccess.WRITE)
    result.store_string(JSON.stringify(report,"  "))
    result.close()
    print("WINTER2_CAPTURE ",race.track.track_id," failed=",bad)
    race.queue_free()
    dynamic_map = null
    await process_frame
    await process_frame
    quit(int(bad))

# This is a fixture reference line, in actual track metres.
func line_point(distance: float) -> Vector2:
    if is_park:
        match OS.get_environment("SNOW_PATH"):
            "straight": return Vector2(23.0,32.0)-Vector2(0.0,minf(distance,44.0))
            "curve": return CIRCLE_CENTRE+20.0*Vector2(cos(distance/20.0),sin(distance/20.0))
            "eight": return CIRCLE_CENTRE+Vector2(10.0*sin(distance/RADIUS),5.5*sin(2.0*distance/RADIUS))
        var angle := distance / RADIUS
        return CIRCLE_CENTRE + RADIUS * Vector2(cos(angle),sin(angle))
    var along := fposmod(float(race.track.length_metres)*0.18+distance,float(race.track.length_metres))
    var arc: PackedFloat32Array = race.track.arc_lengths
    var idx := clampi(arc.bsearch(along)-1,0,arc.size()-1)
    var a: Vector2 = race.track.centerline[idx]
    var b: Vector2 = race.track.centerline[(idx+1)%arc.size()]
    return a.lerp(b,clampf((along-arc[idx])/maxf(0.001,a.distance_to(b)),0,1))

func ground(p: Vector2) -> Vector3:
    var h: float = race.track.height_from_info(race.track.sample_info(p))
    return Vector3(p.x,h,p.y)

func place(distance: float, slip: float) -> void:
    var p := line_point(distance)
    var tangent := (line_point(distance+0.15)-p).normalized()
    race.model.position = p
    race.model.velocity = tangent*SPEED
    race.model.heading = atan2(tangent.x,-tangent.y) + slip
    race.model.yaw_rate = SPEED/RADIUS if is_park else 0.0
    race.model.slide_hold = 0.5 if absf(slip)>0.1 else 0.0
    race.road_y = ground(p).y
    race.car_y = race.road_y
    race._update_visuals()

func view_at(distance: float, wide := false) -> void:
    var p := line_point(distance)
    var tangent := (line_point(distance+0.25)-p).normalized()
    var side := Vector2(-tangent.y,tangent.x)
    var target := ground(p-tangent*2.6)
    var offset := (-tangent*9.3 + side*5.0) if not wide else (-tangent*11.5 + side*5.5)
    camera.position = target + Vector3(offset.x,6.6 if wide else 4.1,offset.y)
    camera.look_at(target + Vector3.UP*0.45,Vector3.UP)
    camera.make_current()

func fixed_phase(preset: int) -> void:
    race._apply_time_of_day(preset)
    race.race_environment.restore_atmosphere_state({"phase_seconds":12.0},true)
    race.winter_fx.weather(race.car_root.position,12.0,race.race_environment.snow_quality())

func fresh_scene() -> void:
    place(0,0.0)
    race._process(0)
    view_at(0,true)
    for preset in 4:
        fixed_phase(preset)
        await still("fresh_%d" % preset)
    evidence("fresh")

func repeated_line() -> void:
    await fresh_scene()
    fixed_phase(1)
    var length_m := TAU*RADIUS if is_park else 28.0
    if OS.get_environment("SNOW_PATH") == "straight":
        length_m = 44.0
    elif OS.get_environment("SNOW_PATH") == "curve":
        length_m = 38.0
    var ticks := ceili(length_m/(SPEED*STEP))
    var lap_count := 10 if is_park else 2
    if OS.get_environment("SNOW_SHORT") == "1":
        lap_count = 1
    for lap in range(1,lap_count+1):
        var powder_sum := 0.0
        for n in ticks:
            # Curved tire paths all use the live car and wheel/physics integration.
            # Only the imposed body trajectory is the same on each repeat.
            var dist := length_m*float(n)/float(ticks)
            var yaw := deg_to_rad(26.0 if is_park else 18.0)
            if OS.get_environment("SNOW_PATH") in ["straight","curve"]:
                yaw = 0.0
            place(dist,yaw)
            Input.action_press("throttle",0.82)
            race._physics_process(STEP)
            powder_sum += race.powder
            if n == ticks/2 and lap == 1 and dynamic_map != null:
                var wheels = race.snow_pass.wheels
                sample_origin = (wheels.points[2]+wheels.points[3])*0.5
                sample_across = (wheels.points[3]-wheels.points[2]).normalized()
            if n%4 == 0:
                race._process(STEP*4)
            if n%20 == 0:
                peaks()
        if lap in [1,2,10]:
            if is_park:
                view_at(0,true)
            else:
                view_at(length_m-2.0,true)
            await still("pass_%02d" % lap)
            var label := "pass_%02d" % lap
            if OS.get_environment("SNOW_VIEWS") == "1":
                await gallery(label)
            evidence(label)
            stage_stats[label]["mean_wheel_powder"] = powder_sum/ticks
            if sample_origin.is_finite():
                var depths := PackedFloat32Array()
                for k in range(-30,31):
                    depths.append(dynamic_map.depth_mm(sample_origin+sample_across*float(k)*0.10))
                stage_stats[label]["depth_transect_mm"] = Array(depths)
                stage_stats[label]["transect_origin_m"] = str(sample_origin)
                stage_stats[label]["transect_increment_m"] = str(sample_across*0.10)
    Input.action_release("throttle")
    var old_transform := camera.transform
    var old_pose: Vector3 = race.car_root.position
    var surface = race.race_environment.winter
    var before_hash := ""
    if dynamic_map != null:
        before_hash = state_digest()
        # Evict pages by visiting another part of the world, independently from
        # the car, then restore the same transform and shader state.
        var far := old_pose+Vector3(220,0,240)
        dynamic_map.focus(far)
        surface.update_snow_view(far,race.race_environment.snow_quality())
        camera.position += far-old_pose
        for frame in 5:
            await RenderingServer.frame_post_draw
        stage_stats["evicted"] = dynamic_map.stats()
        dynamic_map.focus(old_pose)
        surface.update_snow_view(old_pose,race.race_environment.snow_quality())
    camera.transform = old_transform
    await still("return")
    evidence("return")
    if dynamic_map != null:
        var after_hash := state_digest()
        stage_stats["return"]["before_sha256"] = before_hash
        stage_stats["return"]["after_sha256"] = after_hash
        bad = bad or before_hash != after_hash or int(stage_stats["evicted"].active_chunks) != 0
        bad = bad or int(stage_stats["fresh"].map.chunks) != 0 or int(stage_stats["return"].map.chunks) == 0
    if lap_count == 10:
        for preset in 4:
            fixed_phase(preset)
            await still("ten_laps_%d" % preset)
    report["controlled_loops"] = lap_count if is_park else 0
    report["controlled_line_passes"] = lap_count
    report["line_length_m"] = length_m

func motion() -> void:
    fixed_phase(2)
    var p := CIRCLE_CENTRE + Vector2(0,15) if is_park else line_point(0)
    var tangent := Vector2(0,-1) if is_park else (line_point(1)-p).normalized()
    race.model.reset(p,atan2(tangent.x,-tangent.y))
    race.model.velocity = tangent*14.0
    race.road_y = ground(p).y
    race.car_y = race.road_y
    race._update_visuals()
    race._snap_cameras()
    var peak_angle := 0.0
    var perf_only := OS.get_environment("PERF_ONLY") == "1"
    var dynamic_frames := PackedFloat64Array()
    var physics_cost := PackedFloat64Array()
    var presentation_cost := PackedFloat64Array()
    for frame in (72 if perf_only else 120):
        var frame_begin := Time.get_ticks_usec()
        for tick in 5:
            var t := (5*frame+tick)*STEP
            for action in ["throttle","steer_right","steer_left","handbrake","brake"]:
                Input.action_release(action)
            Input.action_press("throttle",0.92 if t < 3.6 else 0.54)
            if t > 0.32 and t < 1.94:
                Input.action_press("steer_right",0.77 if is_park else 0.33)
            if t > 0.75 and t < 1.10:
                Input.action_press("handbrake",1.0)
            if t >= 1.94 and t < 2.75:
                Input.action_press("steer_left",0.40)
            race._physics_process(STEP)
            peak_angle = maxf(peak_angle,absf(race.model.drift_angle))
        var physics_end := Time.get_ticks_usec()
        race._process(1.0/24.0)
        var f: Vector2 = race.model.velocity.normalized()
        var side := Vector2(-f.y,f.x)
        var c: Vector3 = race.car_root.position
        var cam_offset := -f*7.5 - side*3.3
        camera.position = c + Vector3(cam_offset.x,3.1,cam_offset.y)
        camera.look_at(c+Vector3(-f.x*1.0,0.42,-f.y*1.0))
        race.race_environment.restore_atmosphere_state({"phase_seconds":12+frame/24.0},true)
        var presentation_end := Time.get_ticks_usec()
        await RenderingServer.frame_post_draw
        if perf_only:
            RenderingServer.force_sync()
            if frame >= 16:
                dynamic_frames.append(float(Time.get_ticks_usec()-frame_begin)/1000.0)
                physics_cost.append(float(physics_end-frame_begin)/1000.0)
                presentation_cost.append(float(presentation_end-physics_end)/1000.0)
            continue
        if clip_enabled:
            save_frame("frames/%04d" % frame)
        if frame in [0,25,39,54,74,100]:
            save_frame("motion_%03d" % frame)
            evidence("motion_%03d" % frame)
        if frame == 39 and OS.get_environment("MEDIA_ONLY") != "1":
            report["frame_intervals"] = await frame_times(24)
            if race.winter_fx.has_method("contact_stats"):
                report["spray_probe"] = await load("res://tests/winter2_spray_probe.gd").compare(race,camera)
        peaks()
    report["max_drift_angle_degrees"] = peak_angle
    if perf_only:
        report["moving_ms"] = summarize(dynamic_frames)
        report["physics_cpu_ms"] = summarize(physics_cost)
        report["presentation_cpu_ms"] = summarize(presentation_cost)
        report["warmup_frames"] = 16
        report["draw_calls"] = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
        report["snow_map"] = dynamic_map.stats()
        var world = race.race_environment.winter
        report["atlas"] = world.atlas.stats()
        if "geometry" in world:
            report["patch_count"] = world.geometry.active.size()
            report["patches_built"] = world.geometry.built
            report["mesh_build_us"] = world.geometry.build_us
            report["mesh_update_us"] = world.geometry.update_us
            report["cache_misses"] = world.geometry.rebuilt
        report["final_digest"] = state_digest()
    else:
        report["clip_duration_s"] = 5

func gallery(label: String) -> void:
    var old := camera.global_transform
    var dist := 0.50*TAU*RADIUS if is_park else 8.0
    if OS.get_environment("SNOW_PATH") in ["curve","straight","eight"]:
        dist = 18.0
    var p := ground(line_point(dist))
    var t := (ground(line_point(dist+0.15))-p).normalized()
    var side := Vector3(-t.z,0,t.x)
    var world = race.race_environment.winter
    world.update_snow_view(p,race.race_environment.snow_quality())
    camera.position=p+Vector3.UP*11.0
    camera.look_at(p,Vector3.FORWARD)
    await still(label+"_top")
    camera.position=p-t*2.4+side*1.6+Vector3.UP*0.48
    camera.look_at(p+Vector3.UP*0.06,Vector3.UP)
    await still(label+"_macro")
    if label=="pass_10" and is_park:
        # This circle intersects the x=32 m streaming boundary twice.
        var seam := ground(line_point(RADIUS*acos((32.0-CIRCLE_CENTRE.x)/RADIUS)))
        world.update_snow_view(seam,race.race_environment.snow_quality())
        camera.position=seam+Vector3(0.0,6.0,0.0)
        camera.look_at(seam,Vector3.FORWARD)
        await still("tile_seam_x32")
        report["tile_seam_world_m"]=str(seam)
    camera.global_transform=race.chase.global_transform
    camera.fov=race.chase.fov
    await still(label+"_chase")
    camera.fov=58
    camera.global_transform=old
    world.update_snow_view(race.car_root.position,race.race_environment.snow_quality())

func still(label: String) -> void:
    for n in 4:
        await RenderingServer.frame_post_draw
    save_frame(label)

func save_frame(label: String) -> void:
    if root.get_texture().get_image().save_png(folder.path_join(label+".png")) != OK:
        push_error("Could not save "+label)
        bad = true

static func frame_times(n: int) -> Dictionary:
    var raw := PackedFloat64Array()
    for i in 5:
        await RenderingServer.frame_post_draw
    RenderingServer.force_sync()
    for i in n:
        var then := Time.get_ticks_usec()
        await RenderingServer.frame_post_draw
        RenderingServer.force_sync()
        var ms := float(Time.get_ticks_usec()-then)*0.001
        raw.append(ms)
    var result := summarize(raw)
    result["draw_calls"] = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
    return result

static func summarize(raw: PackedFloat64Array) -> Dictionary:
    var ordered := raw.duplicate()
    ordered.sort()
    var total := 0.0
    for value in ordered:
        total += value
    var n := ordered.size()
    return {"p99_ms":ordered[ceili(0.99*n)-1],"samples_ms":Array(raw),"median_ms":(ordered[(n-1)/2]+ordered[n/2])*0.5,
        "p95_ms":ordered[ceili(0.95*n)-1],"fps_over_interval":1000*n/maxf(total,0.001)}

func peaks() -> void:
    var mem := int(Performance.get_monitor(Performance.MEMORY_STATIC))
    resource_peaks["engine_static_bytes"] = maxi(mem,int(resource_peaks.get("engine_static_bytes",0)))
    if dynamic_map != null:
        var map_stats: Dictionary = dynamic_map.stats()
        for key: String in map_stats:
            var value: Variant = map_stats[key]
            if value is int or value is float:
                resource_peaks[key] = maxf(float(resource_peaks.get(key,0)),float(value))
    if race.winter_fx.has_method("contact_stats"):
        var values: Dictionary = race.winter_fx.contact_stats()
        for key: String in ["active_fine","active_clumps","active_ground","pool_instances"]:
            resource_peaks[key] = maxi(int(values.get(key,0)),int(resource_peaks.get(key,0)))

func state_digest() -> String:
    var digest := HashingContext.new()
    digest.start(HashingContext.HASH_SHA256)
    digest.update(var_to_bytes(dynamic_map.snapshot()))
    return digest.finish().hex_encode()

func evidence(label: String) -> void:
    var entry := {"engine_static_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC)),
        "position":str(race.model.position),"speed_kmh":race.model.speed_kmh(),"drift_degrees":race.model.drift_angle}
    if dynamic_map != null:
        entry["map"] = dynamic_map.stats()
    if race.winter_fx.has_method("contact_stats"):
        entry["spray"] = race.winter_fx.contact_stats()
    var world = race.race_environment.winter
    if "geometry" in world:
        entry["mesh_patches"] = world.geometry.active.size()
        entry["geometry_faces"] = world.geometry.faces.size()
    stage_stats[label] = entry
