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
    # CARGO CROSSOVER (owner concept V6 + owner notes): geometry, paint and containers, the jump, the run.
    var cargo_checks := _cargo_geometry(track)
    if cargo_checks != "":
        _fail(cargo_checks)
        return
    var roof := track.site.find_child("Tunnel roof deck", true, false) as MeshInstance3D
    if roof == null:
        _fail("Missing tunnel roof deck node")
        return
    var tunnel_centre: Vector2 = SITE.CARGO_TUNNEL.get_center()
    track.site.update_roofs(tunnel_centre, tunnel_centre + Vector2(0,100))
    if roof.visible:
        _fail("Tunnel deck obscures a car directly under it")
        return
    track.site.update_roofs(tunnel_centre, tunnel_centre + Vector2(0,100), 4.5)
    if not roof.visible:
        _fail("Tunnel deck vanished under a car flying over it")
        return
    track.site.update_roofs(Vector2(0,0), Vector2(0,0))
    if not roof.visible:
        _fail("Tunnel roof never restores after leaving")
        return
    var cargo_result := await _cargo_drive(race)
    if cargo_result != "":
        _fail(cargo_result)
        return
    race.queue_free()
    await process_frame
    print("PASS: Park 2 connected site, %.0f m loop, two continuous laps with plaza access and exit, clear run-ups and landings, visible fences, repeatable stop-to-service, the Cargo Crossover (painted road, containers on the straights, jump onto / over the tunnel roof) and a scored CARGO RUN through every checkpoint" %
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

## Cargo Crossover invariants: the road is clear and continuous, containers never stand in it and
## line the straights, there is no concrete on the ground (rails only on the raised road), the tunnel
## has two walls and a roof that is also the top of the landing ramp, and the CARGO RUN gates follow
## the road in order.
func _cargo_geometry(track: NitroParkTrack) -> String:
    var lane_in := SITE.cargo_route("in", 1.0)
    var lane_out := SITE.cargo_route("out", 1.0)
    var approach: Dictionary = SITE.CARGO_RAMPS[SITE.CARGO_APPROACH]
    var landing: Dictionary = SITE.CARGO_RAMPS[SITE.CARGO_LANDING]
    var approach_lip: Vector2 = approach.start + Vector2(approach.dir) * float(approach.run)
    if lane_in[-1].distance_to(approach_lip) > 0.05 or lane_out[0].distance_to(landing.start) > 0.05:
        return "Cargo route does not meet the approach lip and the landing deck"
    # Owner: ramps close together, the landing ramp starts at the tunnel roof's height.
    if absf(landing.start.x - SITE.CARGO_TUNNEL.end.x) > 0.01 or absf(float(landing.flat) - SITE.CARGO_TUNNEL.size.x) > 0.01:
        return "The landing deck does not begin as the tunnel roof"
    if absf(float(landing.rise) - SITE.CARGO_ROOF_TOP) > 0.001 or SITE.cargo_deck_height(SITE.CARGO_TUNNEL.get_center()) != SITE.CARGO_ROOF_TOP:
        return "The landing ramp is not at roof height"
    var gap := approach_lip.distance_to(landing.start)
    if gap < 1.5 or gap > 4.0:
        return "The approach lip should stand close to the roof (1.5-4 m), is %.2f m" % gap
    if float(approach.rise) <= SITE.CARGO_ROOF_TOP + 1.0:
        return "The approach lip must be clearly above the roof"
    var length := _open_length(lane_in) + gap + _open_length(lane_out)
    if length < 1200.0 or length > 1400.0:
        return "Cargo route length %.0f m outside the concept's ~1.3 km" % length
    var solids: Array[Rect2] = []
    for c in SITE.yard_containers():
        if c.solid:
            var r := SITE.container_rect(c)
            solids.append(r)
            if not SITE.BOUNDS.has_point(r.position) or not SITE.BOUNDS.has_point(r.end):
                return "Container outside the site at " + str(c.at)
    for c in SITE.yard_containers():
        if c.lift > 0.0:
            var under := false
            for r in solids:
                if r.has_point(c.at):
                    under = true
            if not under:
                return "A stacked container floats at " + str(c.at)
    # The road itself is clear: a car body at every centre-line metre touches nothing, and no
    # container stands on the road or its lines.
    for lane in [lane_in, lane_out]:
        for i in range(lane.size()):
            var p: Vector2 = lane[i]
            if _on_cargo_deck(p, 3.0) or SITE.CARGO_GAP.has_point(p):
                continue   # the raised road (ramps, gap, roof): driven by the jump below
            for r in solids:
                if SITE.CARGO_TUNNEL.grow(1.0).has_point(p):
                    break   # the tunnel walls stand at the edge lines by design (bore checked below)
                if p.distance_to(p.clamp(r.position, r.end)) < SITE.CARGO_ROAD_WIDTH * 0.5 + 0.05:
                    return "Container on the road at " + str(p)
            if SITE.cargo_ramp_rect(approach).grow(4.6).has_point(p) or SITE.cargo_ramp_rect(landing).grow(4.6).has_point(p):
                continue   # next to the ramp blocks
            var along: Vector2 = lane[mini(i + 1, lane.size() - 1)] - lane[maxi(i - 1, 0)]
            var heading := atan2(along.x, -along.y)
            if track.resolve_body(p, heading, Vector2.ZERO).hit:
                return "Cargo road blocked at " + str(p)
    # Containers line the straights (owner): each road container stands just off the edge line.
    if SITE.CARGO_ROAD_CONTAINERS.size() < 40:
        return "Too few containers lining the straights (%d)" % SITE.CARGO_ROAD_CONTAINERS.size()
    var all_lanes := lane_in.duplicate()
    all_lanes.append_array(lane_out)
    for row: Array in SITE.CARGO_ROAD_CONTAINERS:
        var r := SITE.container_rect({"at": Vector2(row[0], row[1]), "vertical": row[2],
            "length": SITE.CONTAINER_LEN if int(row[3]) == 40 else SITE.CONTAINER_SHORT})
        var nearest := INF
        for p in all_lanes:
            nearest = minf(nearest, p.distance_to(p.clamp(r.position, r.end)))
        if nearest < SITE.CARGO_ROAD_WIDTH * 0.5 + 0.6 or nearest > SITE.CARGO_ROAD_WIDTH * 0.5 + 1.2:
            return "Road container at %s is %.2f m from the centre line" % [str(r.get_center()), nearest]
    # No concrete on the ground: every rail piece runs along a raised deck.
    var roof_rails := 0
    for piece in SITE.cargo_barriers():
        var mid: Vector2 = (Vector2(piece.a) + Vector2(piece.b)) * 0.5
        if not _on_cargo_deck(mid, 1.2):
            return "A ground barrier remains at " + str(mid)
        if float(piece.bottom) > 0.0:
            roof_rails += 1
    if roof_rails < 2:
        return "The tunnel roof has no guard rails"
    # Tunnel: two container walls, a 7+ m lower road between them, the steel deck over both.
    var left := Rect2()
    var right := Rect2()
    for r in solids:
        if r.has_point(Vector2(SITE.CARGO_LOWER_X - 5.1, SITE.CARGO_UPPER_Z)):
            left = r
        if r.has_point(Vector2(SITE.CARGO_LOWER_X + 5.1, SITE.CARGO_UPPER_Z)):
            right = r
    if left.size == Vector2.ZERO or right.size == Vector2.ZERO:
        return "Tunnel walls missing"
    var bore := right.position.x - left.end.x
    if bore < 7.0 or bore > 8.5:
        return "Tunnel bore should be 7-8.5 m, is %.2f" % bore
    if SITE.CARGO_TUNNEL.position.x > left.position.x + 0.2 or SITE.CARGO_TUNNEL.end.x < right.end.x - 0.2:
        return "Tunnel deck does not rest on both walls"
    if left.size.y < SITE.CARGO_ROAD_WIDTH + 2.0:
        return "Tunnel walls do not cover the upper road"
    # Under the roof the lower road is clear (the roof rails hang from the deck)...
    for z in range(-12, 13, 2):
        var p := Vector2(SITE.CARGO_LOWER_X, SITE.CARGO_UPPER_Z + z)
        if track.resolve_body(p, PI, Vector2.ZERO).hit:
            return "Lower road under the jump blocked at " + str(p)
    # ...while on the roof those rails keep the car on the deck.
    var rail_probe := Vector2(SITE.CARGO_LOWER_X, SITE.CARGO_UPPER_Z + SITE.CARGO_ROAD_WIDTH * 0.5 + 0.4)
    var landing_deck := SITE.RAMPS.size() + SITE.CARGO_LANDING
    if track.site.resolve_contact(rail_probe, -PI * 0.5, 0.9, 2.2, landing_deck, SITE.CARGO_ROOF_TOP).length() < 0.05:
        return "Nothing keeps a car on the tunnel roof"
    if track.site.resolve_contact(rail_probe, PI, 0.9, 2.2, -1, 0.0).length() > 0.0:
        return "The roof rails block the lower road"
    # CARGO RUN gates: start, checkpoints every ~45 m along the road (never in the jump zone), finish.
    var gates := SITE.cargo_run_gates()
    if str(gates[0].kind) != "start" or str(gates[-1].kind) != "finish" or gates.size() < 22:
        return "CARGO RUN needs a start, 20+ checkpoints and a finish (%d gates)" % gates.size()
    for k in range(1, gates.size() - 1):
        var g: Dictionary = gates[k]
        if SITE.CARGO_JUMP_ZONE.has_point(g.at):
            return "A checkpoint sits in the jump zone at " + str(g.at)
        var on_road := INF
        for p in all_lanes:
            on_road = minf(on_road, p.distance_to(g.at))
        if on_road > 0.6:
            return "A checkpoint is off the road at " + str(g.at)
    for prop in SITE.stunt_props():
        var at := Vector2(prop.at.x, prop.at.z)
        if SITE.INDUSTRIAL.has_point(at):
            for r in solids:
                if r.grow(0.3).has_point(at):
                    return "A carton starts inside a container at " + str(at)
    print("CARGO_GEOMETRY length=%.0f m gap=%.2f m bore=%.2f m rails=%d (roof %d) containers=%d (lining %d) checkpoints=%d" %
        [length, gap, bore, SITE.cargo_barriers().size(), roof_rails, SITE.yard_containers().size(),
        SITE.CARGO_ROAD_CONTAINERS.size(), gates.size() - 2])
    return ""

## A point on (or within `margin` of) the footprint of a cargo deck, including the tunnel roof.
static func _on_cargo_deck(p: Vector2, margin: float) -> bool:
    for r: Dictionary in SITE.CARGO_RAMPS:
        var dir: Vector2 = r.dir
        var rel: Vector2 = p - Vector2(r.start)
        var progress := rel.dot(dir)
        if progress >= -margin and progress <= float(r.run) + margin and absf(rel.dot(Vector2(-dir.y, dir.x))) <= float(r.width) * 0.5 + margin:
            return true
    return false

## The real drive model on the whole Cargo Crossover: crawling off the lip falls into the gap and
## returns the car to the run-up; a slow jump drops onto the tunnel roof and drives down the
## landing ramp; then a scored CARGO RUN from the G1 start box, with a committed jump, to G2 META.
func _cargo_drive(race: Node3D) -> String:
    var air = race.park.air
    var run: NitroParkCargoRun = race.park.cargo_run
    run.persist = false
    var approach: Dictionary = SITE.CARGO_RAMPS[SITE.CARGO_APPROACH]
    var landing: Dictionary = SITE.CARGO_RAMPS[SITE.CARGO_LANDING]
    var approach_lip: Vector2 = approach.start + Vector2(approach.dir) * float(approach.run)
    var landing_deck: int = SITE.RAMPS.size() + SITE.CARGO_LANDING
    # 1. Negative control: crawling off the lip at 7 km/h does not reach the roof.
    var failures_before: int = air.failures
    race.model.reset(Vector2(approach.start) + Vector2(6, 0), SITE.CARGO_RETRY_HEADING)
    var short := false
    for tick in range(2400):
        Input.action_press("throttle", clampf(0.2 + (7.0 - race.model.speed_kmh()) * 0.1, 0.0, 1.0))
        if race.model.speed_kmh() > 8.0:
            Input.action_press("brake", 0.4)
        else:
            Input.action_release("brake")
        race._physics_process(DT)
        if air.failures > failures_before:
            short = true
            break
        if air.deck == landing_deck:
            break
    Input.action_release("throttle")
    Input.action_release("brake")
    if not short:
        return "A 7 km/h roll off the lip did not come down short (at %s, deck %d)" % [str(race.model.position), air.deck]
    if race.model.position.distance_to(SITE.CARGO_RETRY) > 0.5 or race.model.speed_mps() > 0.5 or air.airborne:
        return "A short jump did not return the car to the run-up (at %s)" % str(race.model.position)
    # 2. Too slow for the big jump (30 km/h): the car drops onto the tunnel roof and drives down.
    race.model.reset(Vector2(approach.start) + Vector2(18, 0), SITE.CARGO_RETRY_HEADING)
    race.model.velocity = Vector2.LEFT * (30.0 / 3.6)
    var roof_landing := false
    var down := false
    failures_before = air.failures
    for tick in range(1500):
        Input.action_press("throttle", clampf(0.3 + (30.0 - race.model.speed_kmh()) * 0.1, 0.0, 1.0))
        var was_airborne: bool = air.airborne
        race._physics_process(DT)
        if was_airborne and not air.airborne and air.deck == landing_deck:
            var progress: float = (race.model.position - Vector2(landing.start)).dot(Vector2(landing.dir))
            roof_landing = progress < float(landing.flat) and absf(air.height - SITE.CARGO_ROOF_TOP) < 0.01
        if air.failures > failures_before:
            break
        if race.model.position.x < Vector2(landing.start).x - float(landing.run) - 2.0 and air.height < 0.01 and air.deck < 0:
            down = true
            break
    Input.action_release("throttle")
    if not roof_landing or not down:
        return "A 30 km/h jump did not land on the roof and drive down the landing ramp (roof %s, down %s, at %s)" % \
            [roof_landing, down, str(race.model.position)]
    # 3. The START button appears only for a car standing in the start box.
    race.model.reset(SITE.CARGO_START_BOX.get_center() + Vector2(4, 0), PI * 0.5)
    race._physics_process(DT)
    if not run.button_visible():
        return "No START CARGO RUN button for a car standing at G1"
    race.model.reset(SITE.CARGO_START_BOX.get_center() + Vector2(0, -30), PI * 0.5)
    race._physics_process(DT)
    if run.button_visible():
        return "START CARGO RUN shown away from the start box"
    # A skipped checkpoint is noticed and the run would not count.
    race.model.reset(SITE.CARGO_START_BOX.get_center() + Vector2(4, 0), PI * 0.5)
    race._physics_process(DT)
    if not run.press_button() or not run.is_running():
        return "START CARGO RUN did not start a run"
    var gates := SITE.cargo_run_gates()
    run._gate_step(Vector2(gates[0].at) - Vector2(gates[0].dir), Vector2(gates[0].at) + Vector2(gates[0].dir))
    run._gate_step(Vector2(gates[3].at) - Vector2(gates[3].dir), Vector2(gates[3].at) + Vector2(gates[3].dir))
    if run.missed != 2 or run.next_gate != 4:
        return "Cutting from checkpoint 0 to 3 was not seen as two missed checkpoints (%d)" % run.missed
    run.cancel("TEST")
    # 4. The full route from G1 START, with the committed jump, to G2 META, as a scored run.
    # The full route from G1 START, with the committed jump, to G2 META.
    var path := PackedVector2Array()
    for k in range(10, 0, -1):
        path.append(SITE.CARGO_START_LINE - Vector2(k, 0))   # from the start box
    var lane_in := SITE.cargo_route("in", 1.0)
    for p in lane_in:
        if p.x > SITE.CARGO_START_LINE.x - 0.5:
            path.append(p)
    var lip_index := path.size() - 1
    for k in range(1, 3):
        path.append(approach_lip.lerp(landing.start, k / 3.0))
    path.append_array(SITE.cargo_route("out", 1.0))
    race.model.reset(SITE.CARGO_START_LINE - Vector2(10, 0), PI * 0.5)
    race._physics_process(DT)
    if not run.press_button():
        return "Could not start the scored CARGO RUN"
    race.park.stunts.reset()
    var walls_before: int = race.wall_collision_count
    var launches_before: int = air.launches
    failures_before = air.failures
    var cursor := 0
    var top_over_deck := 0.0
    var landed_on_ramp := false
    var launch_kmh := 0.0
    var stuck := 0
    var reverse_ticks := 0
    var reversals := 0
    var stuck_at: Array[String] = []
    var best_cursor := 0
    var last_progress_tick := 0
    var pinned := 0
    var jump_attempts := 1
    var drive_ticks := 0
    for tick in range(60000):
        var model: NitroDriveModel = race.model
        var nearest := INF
        for i in range(maxi(cursor - 3, 0), mini(cursor + 14, path.size())):
            var d := model.position.distance_squared_to(path[i])
            if d < nearest:
                nearest = d
                cursor = i
        if air.failures > failures_before:
            # As a player would: a short jump puts the car back on the run-up; go again.
            failures_before = air.failures
            jump_attempts += 1
            if jump_attempts > 3:
                return "Three jump attempts failed (last launch %.0f km/h)" % launch_kmh
            launch_kmh = 0.0
            cursor = lip_index - 60
            best_cursor = 0
            last_progress_tick = tick
            for i in range(lip_index - 70, lip_index):
                if model.position.distance_squared_to(path[i]) < model.position.distance_squared_to(path[cursor]):
                    cursor = i
            continue
        if nearest > 6.0 * 6.0 and tick > 120:
            return "Cargo driver left the road at %s (%.1f m, point %d/%d)" % [str(model.position), sqrt(nearest), cursor, path.size()]
        if air.airborne:
            if launch_kmh == 0.0:
                launch_kmh = model.speed_kmh()
            if SITE.CARGO_TUNNEL.has_point(model.position):
                top_over_deck = maxf(top_over_deck, air.height - SITE.CARGO_ROOF_TOP)
        if air.deck == SITE.RAMPS.size() + SITE.CARGO_LANDING:
            landed_on_ramp = true
        drive_ticks = tick
        if cursor >= path.size() - 3:
            break
        var look := clampi(int(model.speed_mps() * LOOK_S), 3, 8)
        var aim := path[mini(cursor + look, path.size() - 1)] - model.position
        var error := wrapf(atan2(aim.x, -aim.y) - model.heading, -PI, PI)
        var steer := clampf(error * STEER_GAIN, -1.0, 1.0)
        # Speed plan: the slowest corner ahead (lateral 5.5 m/s2), reachable by braking at 5 m/s2.
        var target := 48.0
        for k in range(3, 34, 2):
            var radius := _radius(path, cursor + k)
            var corner := sqrt(LATERAL * radius)
            target = minf(target, sqrt(corner * corner + 2.0 * 5.0 * k) * 3.6)
        if cursor > lip_index - 48 and cursor <= lip_index + 30:
            target = 60.0   # the middle of the landing-ramp window (45-68 km/h)
        # A nose pressed into a wall: back out with opposite lock, as a player would.
        # Stuck = no progress along the route for 1.5 s (nose against a wall, scraping along it).
        if cursor > best_cursor:
            best_cursor = cursor
            last_progress_tick = tick
        # ...or the nose pinned against a wall, scraping sideways along it at walking pace.
        if model.speed_kmh() < 8.0 and absf(error) > 0.9 and reverse_ticks == 0 and not air.airborne:
            pinned += 1
        else:
            pinned = 0
        stuck = 61 if (tick - last_progress_tick > 180 or pinned > 120) and reverse_ticks == 0 else 0
        if stuck > 60:
            pinned = 0
            last_progress_tick = tick + 110
            stuck_at.append("(%.0f, %.0f)" % [model.position.x, model.position.y])
            reverse_ticks = 110
            stuck = 0
            reversals += 1
        if reverse_ticks > 0:
            reverse_ticks -= 1
            Input.action_release("throttle")
            Input.action_press("brake", 1.0)
            Input.action_press("steer_left", maxf(steer, 0.0))
            Input.action_press("steer_right", maxf(-steer, 0.0))
            race._physics_process(DT)
            continue
        Input.action_press("steer_left", maxf(-steer, 0.0))
        Input.action_press("steer_right", maxf(steer, 0.0))
        Input.action_press("throttle", clampf(0.40 + (target - model.speed_kmh()) * 0.11, 0.0, 1.0))
        var brake := clampf((model.speed_kmh() - target - 4.0) * 0.08, 0.0, 1.0)
        if brake > 0.0:
            Input.action_press("brake", brake)
        else:
            Input.action_release("brake")
        race._physics_process(DT)
    for action in ["steer_left", "steer_right", "throttle", "brake"]:
        Input.action_release(action)
    if cursor < path.size() - 3:
        return "Cargo driver did not reach G2 META (%d/%d at %s)" % [cursor, path.size(), str(race.model.position)]
    if air.launches == launches_before or not landed_on_ramp:
        return "The committed run did not launch and land on the roof / landing ramp"
    if top_over_deck < 1.0:
        return "The committed jump did not clear the tunnel roof (%.2f m over it)" % top_over_deck
    for k in range(240):
        race._physics_process(DT)   # roll over the finish line
        if not run.is_running():
            break
    var result: Dictionary = run.last_result
    if run.is_running() or result.is_empty():
        return "The CARGO RUN did not finish at G2 META (gate %d/%d)" % [run.next_gate, run.gate_count()]
    if not bool(result.valid) or int(result.missed) != 0 or int(result.score) <= 0:
        return "The full CARGO RUN was not a valid scored run: %s" % str(result)
    var walls: int = race.wall_collision_count - walls_before
    print("CARGO_DRIVE launch=%.0f km/h top_over_deck=%.2f m jump_attempts=%d wall_contacts=%d reversals=%d carton_contacts=%d time=%.1f s reversed_at=%s" %
        [launch_kmh, top_over_deck, jump_attempts, walls, reversals, race.park.stunts.contacts, drive_ticks * DT, ", ".join(stuck_at)])
    print("CARGO_RUN score=%d time=%.1f s checkpoints=%d missed=%d best_chain=%d" %
        [int(result.score), float(result.time), run.checkpoint_count(), int(result.missed), int(result.best_chain)])
    return ""

static func _open_length(line: PackedVector2Array) -> float:
    var total := 0.0
    for i in range(line.size() - 1):
        total += line[i].distance_to(line[i + 1])
    return total

## Scripted Cargo driver: corner speed from lateral 3 m/s2, look-ahead 0.4 s, steering gain 2.5.
const LATERAL := 3.0
const LOOK_S := 0.4
const STEER_GAIN := 2.5

static func _radius(path: PackedVector2Array, i: int) -> float:
    var a := path[clampi(i - 3, 0, path.size() - 1)]
    var b := path[clampi(i, 0, path.size() - 1)]
    var c := path[clampi(i + 3, 0, path.size() - 1)]
    var cross := absf((b - a).cross(c - a))
    if cross < 0.0001:
        return 1000.0
    return a.distance_to(b) * b.distance_to(c) * c.distance_to(a) / (2.0 * cross)
