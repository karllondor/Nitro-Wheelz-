extends SceneTree
## Task 05 focused runtime regression. No production preference is written.
const RACE = preload("res://scenes/race.tscn")
const RIBBONS = preload("res://scripts/race/tyre_mark_ribbons.gd")
const LAYOUT = preload("res://scripts/park/park_layout.gd")
const SITE = preload("res://scripts/park/park_site.gd")
const PROTOCOL = preload("res://scripts/net/net_protocol.gd")
var failures := PackedStringArray()

class RoadStub:
    extends RefCounted
    var closed_loop := false
    var centerline: Array[Vector2] = [Vector2(0,0),Vector2(0,-10),Vector2(0,-20)]
    var left_edge: Array[Vector2] = [Vector2(-5,0),Vector2(-5,-10),Vector2(-5,-20)]
    var right_edge: Array[Vector2] = [Vector2(5,0),Vector2(5,-10),Vector2(5,-20)]
    func _segment_count() -> int:
        return 2
    func hy(i: int) -> float:
        return [0.0,2.0,3.0][i]
    func sample_info(p: Vector2) -> Dictionary:
        return {"index":clampi(floori(-p.y/10.0),0,1)}

func _initialize() -> void:
    call_deferred("_run")

func _check(ok: bool,msg: String) -> void:
    if not ok:
        failures.append(msg)

func _run() -> void:
    var ribbons = RIBBONS.new()
    root.add_child(ribbons)
    var road := RoadStub.new()
    var surface: PackedVector3Array = ribbons.sample_surface(road,false,0,Vector2(1,-5))
    _check(surface.size()==2,"road triangle must be found")
    if surface.size()==2:
        _check(absf(surface[0].y-1.095)<0.0001,"exact sloped triangle height plus lift")
        _check(surface[1].is_equal_approx(Vector3(0,1,0.2).normalized()),"geometric uphill normal")
    _check(ribbons.sample_surface(road,false,0,Vector2(7,-5)).is_empty(),"reject non-asphalt edge")
    _check(is_equal_approx(NitroDriveAudio.tyre_slip_from(20.0,0.0,0.8),0.6),"handbrake uses audio threshold")
    _check(NitroDriveAudio.tyre_slip_from(5.0,0.0,0.8)==0.0,"low-speed straight braking is not slip")
    _check(NitroDriveAudio.tyre_slip_from(15.0,10.1,0.0)>=NitroDriveAudio.SLIP_MARK_THRESHOLD,"drift angle matches Task 04")
    _check(NitroDriveAudio.tyre_slip_from(15.0,-15.0,0.0)==NitroDriveAudio.tyre_slip_from(15.0,15.0,0.0),"signed angle symmetry")
    # Three samples form two joined quads per wheel; compare the EXACT shared
    # positions across the turn, not just the nominal centreline.
    ribbons.sample_pair(road,false,0,Vector2(-1,-1),Vector2(1,-1))
    ribbons.sample_pair(road,false,0,Vector2(-1,-1.5),Vector2(1,-1.5))
    ribbons.sample_pair(road,false,0,Vector2(-0.8,-2),Vector2(1.2,-2))
    _check(ribbons.triangle_count()==8,"two pairs of four triangles")
    var vertices: PackedVector3Array = ribbons.active_vertices
    if vertices.size()>=24:
        _check(vertices[1]==vertices[12] and vertices[5]==vertices[14],"no gap or overlap at shared join")
        var width := Vector2(vertices[1].x,vertices[1].z).distance_to(Vector2(vertices[5].x,vertices[5].z))
        _check(absf(width-0.30)<0.0001,"owner-approved 30 cm footprint")
    var old_count: int = ribbons.triangle_count()
    ribbons.break_stroke()
    ribbons.sample_pair(road,false,0,Vector2(-1,-6),Vector2(1,-6))
    _check(ribbons.triangle_count()==old_count,"no connector after slip interruption")
    ribbons.sample_pair(road,false,0,Vector2(-1,-10),Vector2(1,-10))
    _check(ribbons.triangle_count()==old_count,"no connector across a teleport")
    ribbons.clear_marks()
    # Stress the actual chunk writer for 20000 curved samples on the plaza.
    # The printed CPU time measures Godot mesh submission, not GPU rendering.
    var previous_chunk_vertices := PackedVector3Array()
    var peak_triangles := 0
    var peak_vertices := 0
    for i in range(20000):
        if i > 0 and i % 2000 == 0:
            await process_frame
        var a: float = float(i)*0.014
        var direction := Vector2(cos(a),sin(a))
        ribbons.sample_pair(null,true,0,direction*29.0,direction*31.0)
        peak_triangles = maxi(peak_triangles, ribbons.triangle_count())
        peak_vertices = maxi(peak_vertices, ribbons.last_rebuilt_vertices)
        if i == RIBBONS.PAIRS_PER_CHUNK:
            previous_chunk_vertices = ribbons.active_vertices.duplicate()
        elif i == RIBBONS.PAIRS_PER_CHUNK + 1:
            var current: PackedVector3Array = ribbons.active_vertices
            var previous_pair := previous_chunk_vertices.size() - 12
            _check(current.size() == 12 and previous_pair >= 0
                and current[0] == previous_chunk_vertices[previous_pair + 1]
                and current[2] == previous_chunk_vertices[previous_pair + 5]
                and current[6] == previous_chunk_vertices[previous_pair + 7]
                and current[8] == previous_chunk_vertices[previous_pair + 11],
                "both wheel sections match exactly across a chunk boundary")
    _check(ribbons.chunks.size()==RIBBONS.MAX_CHUNKS,"history rolls over at fixed chunk count")
    _check(peak_triangles<=1440,"triangle history bounded")
    _check(peak_vertices<=288,"active rebuild bounded")
    _check(ribbons.update_count==19999,"every moving sample emits on the continuous curve")
    print("SKID PERF: mesh updates=%d mean_us=%.2f max_us=%d retained_triangles=%d chunks=%d peak_triangles=%d peak_rebuilt_vertices=%d" % [
        ribbons.update_count,float(ribbons.update_usec_total)/maxi(ribbons.update_count,1),
        ribbons.update_usec_max,ribbons.triangle_count(),ribbons.chunks.size(),peak_triangles,peak_vertices])
    ribbons.clear_marks()
    _check(ribbons.triangle_count()==0 and ribbons.get_child_count()==0,"clear removes every chunk")
    ribbons.queue_free()
    await process_frame

    ProjectSettings.set_setting("nitro/park_mode","free")
    ProjectSettings.set_setting("nitro/selected_track",PROTOCOL.PARK_PATH)
    var race = RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    await process_frame
    if race.model==null or race.skid_node==null:
        _check(false,"race setup")
        _finish()
        return
    var marks = race.skid_node
    _check(not marks.sample_surface(race.track,true,0,SITE.STUNT.get_center()).is_empty(),"Park stunt asphalt eligible")
    _check(not marks.sample_surface(race.track,true,0,SITE.LOOP[5]).is_empty(),"Park technical loop asphalt eligible")
    # Cargo Run expanded the paved yard from z=106 to z=199 and x=331
    # to x=346. The former grass probe (340,150) is now actual asphalt.
    _check(SITE.INDUSTRIAL.has_point(Vector2(340,150)) and not marks.sample_surface(race.track,true,0,Vector2(340,150)).is_empty(),
        "expanded Cargo Run paving eligible")
    # Probe both sides of the actual new southern pavement edge, inside
    # the Park world and away from the pad, access roads and stunt area.
    var yard_edge := Vector2(SITE.INDUSTRIAL.get_center().x,SITE.INDUSTRIAL.end.y)
    var yard_inside := yard_edge - Vector2(0,0.1)
    var yard_grass := yard_edge + Vector2(0,0.1)
    _check(SITE.INDUSTRIAL.has_point(yard_inside) and SITE.BOUNDS.has_point(yard_grass),
        "Cargo Run edge probes inside the site")
    for paved in SITE.PAVED:
        _check(not paved.has_point(yard_grass),"grass probe outside every paved rectangle")
    _check(not marks.sample_surface(race.track,true,0,yard_inside).is_empty(),"Cargo Run south asphalt edge eligible")
    _check(marks.sample_surface(race.track,true,0,yard_grass).is_empty(),"Park grass excluded beyond Cargo Run")
    # The rendered pad uses twelve chords per corner. This probe is on the
    # real paving but outside the smaller ten-chord approximation.
    var pad_corner := (LAYOUT.PAD_SIZE * 0.5 - Vector2.ONE * LAYOUT.PAD_CORNER) * Vector2(-1, 1)
    var diagonal := Vector2.from_angle(7.0 * PI / 8.0)
    var pad_edge := pad_corner + diagonal * LAYOUT.PAD_CORNER
    _check(not marks.sample_surface(race.track, true, 0, pad_edge - diagonal * 0.04).is_empty(),
        "Park rounded pad includes asphalt between outline tessellations")
    _check(marks.sample_surface(race.track, true, 0, pad_edge + diagonal * 0.04).is_empty(),
        "Park rounded pad excludes grass just outside the paving")
    if race.sfx.has_method("is_active"):
        _check(bool(race.sfx.call("is_active")),"Task 04 explicit activation after ready")

    for mode in range(3):
        race.set_camera_mode(mode,false)
        race.model.velocity=Vector2.ZERO
        race._snap_cameras()
        var camera: Camera3D = root.get_camera_3d()
        _check(camera==(race.overhead if mode==0 else race.chase),"correct camera for mode %d"%mode)
        var initial: Transform3D = camera.global_transform
        var initial_fov: float = camera.fov
        # Input-only negative control: pose is fixed, so camera must not
        # react merely to switching GAS and BRAKE.
        for i in range(60):
            var pressed := "throttle" if i%2==0 else "brake"
            var released := "brake" if i%2==0 else "throttle"
            Input.action_release(released)
            Input.action_press(pressed)
            race._update_camera_view(1.0/60.0)
            _check(camera.global_position.distance_to(initial.origin)<0.005 and
                camera.global_transform.basis.z.angle_to(initial.basis.z)<0.002 and
                absf(camera.fov-initial_fov)<0.01,"stationary input camera jump in mode %d"%mode)
        Input.action_release("throttle")
        Input.action_release("brake")
        race.model.velocity=race.model.forward()*(-0.29)
        race._update_camera_view(2.0)
        for i in range(60):
            var previous: Transform3D = camera.global_transform
            race.model.velocity=race.model.forward()*(-0.31 if i%2==0 else -0.29)
            race._update_camera_view(1.0/60.0)
            _check(camera.global_position.distance_to(previous.origin)<0.25 and
                camera.global_transform.basis.z.angle_to(previous.basis.z)<0.03,"reverse threshold snap in mode %d"%mode)

    _check_drive_transitions(race)
    _check_driven_skid(race)

    race.set_camera_mode(0,false)
    for expected in [1,2,0]:
        race._toggle_camera(false)
        _check(race.camera_mode==expected,"three-mode camera cycle")
    race.model.velocity=Vector2.ZERO
    race.set_camera_mode(1,false)
    race._snap_cameras()
    var old_distance: float = race.chase.position.distance_to(race.car_root.position)
    race.set_camera_mode(2,false)
    race._snap_cameras()
    _check(race.chase.position.distance_to(race.car_root.position)<old_distance*0.85,"close chase really closer")
    var prefs := "user://nitro_task05_camera_test.cfg"
    _check(race._save_camera_preference(2,prefs)==OK and race._load_camera_preference(prefs)==2,"camera preference round trip")
    if FileAccess.file_exists(prefs):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(prefs))

    for viewport_size in [Vector2i(1280,720),Vector2i(720,1280)]:
        root.size=viewport_size
        root.content_scale_size=viewport_size
        await process_frame
        var actual: Vector2 = root.get_visible_rect().size
        _check((actual.y>actual.x)==(viewport_size.y>viewport_size.x),"requested viewport aspect applied")
        for mode in range(3):
            race.set_camera_mode(mode,false)
            race._snap_cameras()
            var camera: Camera3D = root.get_camera_3d()
            var car: Vector3 = race.car_root.global_position
            _check(not camera.is_position_behind(car) and Rect2(Vector2.ZERO,actual).has_point(camera.unproject_position(car)),
                "car in view for mode %d viewport %s"%[mode,str(viewport_size)])

    # Exercise the race integration, including handbrake marks with no score
    # drift, slip interruption, and reset. No scoring/physics step is invoked.
    race.set_camera_mode(2,false)
    race.model.drift_angle=0.0
    race.model.velocity=Vector2(0,-10)
    for i in range(3):
        var prev: Vector2 = race.model.position
        race.model.position += Vector2(0,-0.5)
        race.sfx.drive_tick(36.0,0.0,0.0,0.8,false,0.05)
        race._record_marks(0.05,race.track.sample_info(race.model.position),prev,false)
    _check(marks.triangle_count()>0,"handbrake marks independent of scoring")
    var pre_pause_count: int = marks.triangle_count()
    race._toggle_pause()
    _check(not race.had_skid and marks.triangle_count() == pre_pause_count,
        "pause immediately breaks its active stroke and preserves laid rubber")
    race._toggle_pause()
    var before_resume: Vector2 = race.model.position
    race.model.position += Vector2(0,-0.5)
    race.sfx.drive_tick(36.0,0.0,0.0,0.8,false,0.05)
    race._record_marks(0.05,race.track.sample_info(race.model.position),before_resume,false)
    _check(marks.triangle_count() == pre_pause_count,
        "first sample after resume cannot connect across the pause")
    race.sfx.drive_tick(36.0,0.0,0.0,0.0,false,0.05)
    race._record_marks(0.05,race.track.sample_info(race.model.position),race.model.position,false)
    _check(not race.had_skid,"loss of slip breaks the ribbon immediately")
    race._toggle_pause()
    race._toggle_pause()
    _check(race.camera_mode==2,"pause/resume preserves camera")
    race._restart()
    _check(marks.triangle_count()==0 and marks.get_child_count()==0 and not race.had_skid,"restart clears all marks")
    _check(race.camera_mode==2,"restart preserves selected camera")
    race.queue_free()
    await process_frame
    _finish()

func _check_drive_transitions(race) -> void:
    const DT := 1.0 / 120.0
    # Feed the real race callbacks a repeatable GAS -> BRAKE -> GAS sequence.
    # Measure camera deltas around both zero-speed crossings in every mode.
    for mode in range(3):
        race._restart()
        race.set_camera_mode(mode, false)
        race._snap_cameras()
        var camera: Camera3D = root.get_camera_3d()
        var prior: Transform3D = camera.global_transform
        var max_angle := 0.0
        var max_step := 0.0
        var speeds := PackedFloat32Array()
        for phase in [["throttle", 120], ["brake", 240], ["throttle", 120]]:
            var action: String = phase[0]
            Input.action_press(action)
            for _tick in int(phase[1]):
                race._physics_process(DT)
                race._update_camera_view(DT)
                var current: Transform3D = camera.global_transform
                max_angle = maxf(max_angle, current.basis.z.angle_to(prior.basis.z))
                max_step = maxf(max_step, current.origin.distance_to(prior.origin))
                prior = current
            Input.action_release(action)
            speeds.append(race.model.signed_forward_speed_mps())
        _check(speeds[0] > 4.0 and speeds[1] < -2.0 and speeds[2] > 2.0,
            "driving input reaches forward, reverse and forward in mode %d: %s" % [mode, str(speeds)])
        _check(max_angle < 0.03 and max_step < 0.35,
            "forward/reverse camera remains continuous in mode %d" % mode)
        print("CAMERA TRANSITION: mode=%d speeds=%s max_step_m=%.4f max_angle_deg=%.4f" %
            [mode, str(speeds), max_step, rad_to_deg(max_angle)])
    race._restart()

func _check_driven_skid(race) -> void:
    const DT := 1.0 / 120.0
    Input.action_press("throttle")
    for _tick in 120:
        race._physics_process(DT)
    Input.action_release("throttle")
    _check(race.skid_node.triangle_count() == 0, "straight acceleration leaves no tyre marks")
    Input.action_press("handbrake")
    for _tick in 40:
        race._physics_process(DT)
    var before_teleport: int = race.skid_node.triangle_count()
    _check(before_teleport > 0 and not race.model.is_drifting(),
        "real handbrake input leaves rubber without a scoring drift")
    race.model.position += Vector2(30.0, 0.0)
    race._physics_process(DT)
    _check(race.skid_node.triangle_count() == before_teleport,
        "race rejects a wheel connection after an in-session teleport")
    Input.action_release("handbrake")
    race._restart()

func _finish() -> void:
    if not failures.is_empty():
        for message in failures:
            printerr("FAIL: "+message)
        quit(1)
        return
    print("PASS: Task 05 camera modes, stationary input, forward/reverse transitions, preference, Park surfaces, joined bounded tyre ribbons, pause and restart")
    print("NOT RUN: real device framing, visual clipping, GPU timings or listening")
    quit(0)
