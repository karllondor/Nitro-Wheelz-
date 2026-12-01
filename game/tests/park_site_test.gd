extends SceneTree
## Verify the connected site through the regular Park race scene and driver.
const RACE = preload("res://scenes/race.tscn")
const SITE = preload("res://scripts/park/park_site.gd")
const PLAZA = preload("res://scripts/park/park_layout.gd")
const DT := 1.0 / 120.0

var _service_count := 0

func _initialize() -> void:
    call_deferred("_run")

func _fail(message: String) -> void:
    printerr("FAIL: ", message)
    quit(1)

func _run() -> void:
    ProjectSettings.set_setting("nitro/selected_track", PLAZA.TRACK_PATH)
    ProjectSettings.set_setting("nitro/park_mode", "free")
    ProjectSettings.set_setting("nitro/car_variant", "red")
    var race := RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    var track := race.track as NitroParkTrack
    if track.site == null:
        _fail("Park scene did not load its site")
        return
    for zone in ["Technical Drift Circuit", "Stunt Area", "Car Park", "Japanese Service Station", "Industrial Yard", "Japanese Landscape"]:
        if not track.site.has_node(zone):
            _fail("Missing zone: " + zone)
            return
    # Verify the actual scene preserves the rendering sprint's receiver
    # assumptions, not just the independent Park branch's geometry.
    var asphalt := track.site.find_child("Site asphalt", true, false) as MeshInstance3D
    var lines := track.site.find_child("Circuit and access paint", true, false) as MeshInstance3D
    if asphalt == null or lines == null or not is_equal_approx(race.chase.near, 0.6):
        _fail("Park asphalt/paint or perspective depth precision missing")
        return
    var normals: PackedVector3Array = asphalt.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
    # RenderingServer stores normals as two uint16 octahedral components,
    # even without ARRAY_FLAG_COMPRESS_ATTRIBUTES. For UP, truncating 0.5
    # gives 32767/65535; decoding yields a -1.526e-5 Z component.
    # Component-wise is_equal_approx rejects that valid round trip.
    # 1e-4 allows only ~0.006 degrees, not sideways paint metadata.
    const NORMAL_ROUNDTRIP_TOLERANCE := 0.0001
    if normals.is_empty():
        _fail("Park asphalt has no normals")
        return
    var max_normal_error := 0.0
    for normal in normals:
        if not normal.is_finite() or normal.distance_to(Vector3.UP) > NORMAL_ROUNDTRIP_TOLERANCE:
            _fail("Park asphalt has invalid normal %s (error %.8f)" % [str(normal), normal.distance_to(Vector3.UP)])
            return
        max_normal_error = maxf(max_normal_error, normal.distance_to(Vector3.UP))
    print("PARK_ASPHALT_NORMALS count=%d max_roundtrip_error=%.8f" % [normals.size(),max_normal_error])
    # Negative control: actual widened paint retains its across-line input.
    # Do not let the tolerance hide a missing paint attribute or a sideways road.
    var paint_normals: PackedVector3Array = lines.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
    var across_count := 0
    for normal in paint_normals:
        if absf(normal.y) < NORMAL_ROUNDTRIP_TOLERANCE and Vector2(normal.x,normal.z).length_squared() > 0.99:
            across_count += 1
    if across_count == 0:
        _fail("Park line widening lost its across-line vertex data")
        return
    var paint_material := lines.material_override as ShaderMaterial
    if paint_material == null or paint_material.shader == null or paint_material.shader.code.contains("render_mode unshaded") \
            or not paint_material.shader.code.contains("PROJECTION_MATRIX[3][3]") \
            or lines.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
        _fail("Park paint must remain a projection-aware lit receiver, not a caster")
        return
    var loop := SITE.road(SITE.LOOP, true)
    var entry := SITE.road(SITE.ENTRY_LANE)
    var exit_lane := SITE.road(SITE.EXIT_LANE)
    if loop.size() < 300 or loop[0].distance_to(loop[-1]) > 3.0 or not entry[-1].is_equal_approx(loop[0]):
        _fail("The circuit is not a continuous loop with an entry junction")
        return
    var exit_index := 0
    for i in range(loop.size()):
        if loop[i].distance_to(exit_lane[0]) < loop[exit_index].distance_to(exit_lane[0]):
            exit_index = i
    if loop[exit_index].distance_to(exit_lane[0]) > 2.0 or exit_index < 100:
        _fail("The exit must join the far side of the loop")
        return
    for path in [loop, entry, exit_lane, SITE.road(SITE.STUNT_ACCESS)]:
        for point: Vector2 in path:
            if not SITE.BOUNDS.has_point(point) or track.resolve_body(point, 0.0, Vector2.ZERO).hit:
                _fail("Access or circuit centerline blocked at " + str(point))
                return
    for ramp in SITE.RAMPS:
        var landing: Rect2 = ramp.landing
        var approach: Rect2 = ramp.approach
        var touch_lip: Vector2 = ramp.start + Vector2(0, -float(ramp.run) - 1.0)
        if approach.size.y < 80.0 or landing.size.y < 45.0 or not track.resolve_body(touch_lip, PI, Vector2.ZERO).hit:
            _fail("Ramp interface or exposed rear lip invalid: " + str(ramp.id))
            return
        for point in [landing.get_center(), landing.position + Vector2(4, 4), landing.end - Vector2(4, 4),
                approach.get_center(), Vector2(approach.get_center().x, approach.end.y - 3.0)]:
            if track.resolve_body(point, 0.0, Vector2.ZERO).hit:
                _fail("Ramp approach or landing is occupied at " + str(point))
                return

    # Start at the real spawn, pass the seam twice and exit to the plaza.
    var drive := SITE.road([PLAZA.START_POS, Vector2(-52, 2), Vector2(-115, -43), entry[0]])
    drive.append_array(entry.slice(1, -1))
    drive.append_array(loop)
    drive.append_array(loop)
    drive.append_array(loop.slice(0, exit_index))
    drive.append_array(exit_lane)
    drive.append_array(SITE.road([exit_lane[-1], Vector2(105, -73), Vector2(69, -22), Vector2(32, 10)]).slice(1))
    if not _drive_route(race, drive):
        return
    if race.finished or race.lap != 1 or race.wall_collision_count != 0 or race.net != null:
        _fail("Free-roam loop triggered race logic or came into contact")
        return

    # A fast pass does not count. A stopped visit fires once per entry.
    race.park.repair_requested.connect(func(): _service_count += 1)
    var inside := SITE.REPAIR.get_center()
    race.model.reset(inside, 0.0)
    race.model.velocity = Vector2(0, -12)
    for i in range(8):
        race._physics_process(DT)
    if _service_count != 0:
        _fail("A rolling pass fired the repair signal")
        return
    for visit in range(2):
        race.model.reset(inside, 0.0)
        for i in range(240):
            race._physics_process(DT)
        if _service_count != visit + 1:
            _fail("A stopped visit must fire the repair signal once")
            return
        race.model.reset(Vector2(273, 4), 0.0)
        race._physics_process(DT)

    var contact: Dictionary = track.resolve_body(Vector2(240, 31.3), PI, Vector2(0, 8))
    if not contact.hit or contact.velocity.y > 0.1:
        _fail("Visible industrial fencing did not stop the vehicle")
        return
    # CARGO RUN: a clean lap of the container yard, through the 8 m corridor and under the
    # tunnel, with the real drive model: no wall contact and no carton disturbed.
    var cargo_checks := _cargo_geometry()
    if cargo_checks != "":
        _fail(cargo_checks)
        return
    var roof := track.site.find_child("Tunnel roof containers", true, false) as MeshInstance3D
    if roof == null:
        _fail("Missing tunnel roof node")
        return
    track.site.update_roofs(SITE.TUNNEL_CENTRE, SITE.TUNNEL_CENTRE + Vector2(0,100))
    if roof.visible:
        _fail("Tunnel roof obscures a car directly under it")
        return
    track.site.update_roofs(Vector2(0,0), Vector2(0,0))
    if not roof.visible:
        _fail("Tunnel roof never restores after leaving")
        return
    race.model.reset(Vector2(264.3, 150.0), 0.0)
    race.park.stunts.reset()
    var walls_before: int = race.wall_collision_count
    var lap := SITE.road([Vector2(264.3, 150), Vector2(264.3, 100), Vector2(264.3, 66), Vector2(267, 56),
        Vector2(276, 53.5), Vector2(290, 55), Vector2(310, 55), Vector2(322, 56), Vector2(329, 62),
        Vector2(330, 76), Vector2(329, 86), Vector2(326, 98), Vector2(322, 110), Vector2(321.5, 125),
        Vector2(321, 140), Vector2(321, 152), Vector2(326, 160), Vector2(327, 168), Vector2(320, 179),
        Vector2(308, 181), Vector2(303, 179), Vector2(299, 176), Vector2(292, 174), Vector2(285, 173.5), Vector2(278, 175.5), Vector2(270, 176),
        Vector2(265, 170), Vector2(264.3, 160)])
    if not _drive_route(race, lap):
        return
    if race.wall_collision_count != walls_before or race.park.stunts.contacts != 0:
        _fail("CARGO RUN lap touched a container (%d contacts) or a carton (%d)" %
            [race.wall_collision_count - walls_before, race.park.stunts.contacts])
        return
    race.queue_free()
    await process_frame
    print("PASS: Park 2 connected site, %.0f m loop, two continuous laps with plaza access and exit, clear run-ups and landings, visible fences and repeatable stop-to-service" %
        PLAZA.path_length(loop))
    quit(0)

func _drive_route(race: Node3D, path: PackedVector2Array) -> bool:
    var cursor := 0
    var max_error := 0.0
    for tick in range(60000):
        var model: NitroDriveModel = race.model
        var nearest := INF
        for i in range(maxi(cursor - 3, 0), mini(cursor + 12, path.size())):
            var d := model.position.distance_squared_to(path[i])
            if d < nearest:
                nearest = d
                cursor = i
        if cursor > 20:
            max_error = maxf(max_error, sqrt(nearest))
        if nearest > 6.5 * 6.5 and tick > 120:
            _fail("Starter car left the corridor at %s (%.1f m at point %d/%d)" %
                [str(model.position), sqrt(nearest), cursor, path.size()])
            return false
        if cursor >= path.size() - 3:
            Input.action_release("steer_left")
            Input.action_release("steer_right")
            Input.action_release("throttle")
            print("Park route drive %.1f s, worst centerline error %.2f m" % [tick * DT, max_error])
            return true
        var aim := path[mini(cursor + 5, path.size() - 1)] - model.position
        var error := wrapf(atan2(aim.x, -aim.y) - model.heading, -PI, PI)
        var steer := clampf(error * 1.85, -1.0, 1.0)
        var target := lerpf(38.0, 27.0, absf(steer))
        Input.action_press("steer_left", maxf(-steer, 0.0))
        Input.action_press("steer_right", maxf(steer, 0.0))
        Input.action_press("throttle", clampf(0.40 + (target - model.speed_kmh()) * 0.11, 0.0, 1.0))
        race._physics_process(DT)
    _fail("Driver did not complete the loop and exit (%d/%d at %s)" % [cursor, path.size(), str(race.model.position)])
    return false

## Container yard invariants: the corridor really is open and drivable, the tunnel really
## has a roof above a gap, and no container footprint overlaps another or blocks the gate.
func _cargo_geometry() -> String:
    var boxes := SITE.yard_containers()
    var solids: Array[Rect2] = []
    for c in boxes:
        if c.solid:
            solids.append(SITE.container_rect(c))
    var centre: Vector2 = SITE.TUNNEL_CENTRE
    for p in [centre, centre + Vector2(0, -40), centre + Vector2(0, 40), centre + Vector2(3, 0), centre + Vector2(-3, 0)]:
        for r in solids:
            if r.has_point(p):
                return "Tunnel corridor is blocked at " + str(p)
    for c in boxes:
        if c.lift > 0.0 and not c.solid:
            var under := false
            for r in solids:
                if r.has_point(c.at):
                    under = true
            if not under:
                return "A stacked container floats at " + str(c.at)
    var roofs := SITE.tunnel_roofs()
    if roofs.size() != SITE.TUNNEL_ROOFS:
        return "Tunnel roof missing"
    var left := Rect2()
    var right := Rect2()
    for r in solids:
        if r.has_point(centre + Vector2(-5.3, 0)):
            left = r
        if r.has_point(centre + Vector2(5.3, 0)):
            right = r
    if left.size == Vector2.ZERO or right.size == Vector2.ZERO:
        return "Tunnel supports missing"
    var gap := right.position.x - left.end.x
    if gap < 7.0 or gap > 9.0:
        return "Tunnel gap should be 7-9 m, is %.2f" % gap
    for roof in roofs:
        if roof.at.x - SITE.CONTAINER_LEN * 0.5 > left.end.x - 0.5 or roof.at.x + SITE.CONTAINER_LEN * 0.5 < right.position.x + 0.5:
            return "Tunnel roof does not rest on both walls"
    # Every carton stack stands on open pavement, away from the containers.
    for prop in SITE.stunt_props():
        var at := Vector2(prop.at.x, prop.at.z)
        if SITE.INDUSTRIAL.has_point(at):
            for r in solids:
                if r.grow(0.3).has_point(at):
                    return "A carton starts inside a container at " + str(at)
    return ""
