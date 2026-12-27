extends RefCounted
const Take = preload("replay_take.gd")
const Sightlines = preload("replay_sightlines.gd")
const Framing = preload("replay_framing.gd")
enum {WIDE, TRACKSIDE, ORBIT, LOW, WHEEL, TOP, CHASE, CLOSE, BUMPER, DRONE, AUTO, CUSTOM, AERIAL, FRONT_ATTACK, SIDE_PROFILE, HIGH_REAR, GRAPHIC, REAR_HERO, FRONT_DRONE}
const NAMES := ["Drone wide", "Trackside approach / follow", "Side / Orbit", "Low chase",
    "Wheel detail", "TOP-DOWN", "CHASE", "CHASE CLOSE", "Bumper detail", "Rear Drone",
    "AUTO", "Manual", "Aerial Establishing", "Front Attack", "Side Profile",
    "High Rear 3/4", "Graphic Overhead", "Rear Hero", "Front Drone"]
const AUTO_LIBRARY := [TRACKSIDE, AERIAL, FRONT_ATTACK, SIDE_PROFILE, HIGH_REAR,
    DRONE, GRAPHIC, REAR_HERO, FRONT_DRONE]
const LEGACY_MANUAL := [WIDE, ORBIT, LOW, WHEEL, TOP, CHASE, CLOSE, BUMPER]
var camera: Camera3D
var track: NitroDriftTrack
var take: Take
var drone := preload("replay_drone.gd").new()
var front_drone := preload("replay_drone.gd").new()
var sight := Sightlines.new()
var starts := PackedFloat32Array()
var cuts := PackedInt32Array()
var checked_slots := 0
var anchors := PackedVector3Array()
var mode := AUTO
var active := TRACKSIDE
var used_fallback := false
var custom_pose := Transform3D.IDENTITY
var relative := true
var custom_fov := 50.0
var custom_size := 14.0
var custom_projection := Camera3D.PROJECTION_PERSPECTIVE
var frame_locked := false
var locked_transform := Transform3D.IDENTITY
var locked_fov := 50.0
var locked_size := 14.0
var locked_projection := Camera3D.PROJECTION_PERSPECTIVE
var has_custom := false
var pivot := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var roll := 0.0
var distance := 12.0
var saved_mode := AUTO

func setup(cam: Camera3D, road: NitroDriftTrack, data: Take) -> void:
    camera = cam
    track = road
    take = data
    sight.build(road)
    var t := 0.0
    var shot_count := maxi(1,roundi(take.duration()/4.4))
    for slot in shot_count:
        var mid := take.sample(t+2.2)
        var arc := mid[Take.ARC]
        var before := road._road_at_arc(arc-12.0)
        var after := road._road_at_arc(arc+12.0)
        var bend: float = Vector2(before.across).cross(Vector2(after.across))
        var at := road._road_at_arc(arc)
        var idx := clampi(road.arc_lengths.bsearch(arc)-1,0,road.halfwidths.size()-1)
        var offset := Vector2(at.across) * (road.halfwidths[idx]+3.0) * (-1.0 if bend > 0 else 1.0)
        var centre := Vector2(at.centre)
        var anchor := Vector3(centre.x+offset.x, float(at.y)+4.2, centre.y+offset.y)
        var subject := Take.position_of(mid) + Vector3.UP
        if road is NitroParkTrack:
            var side := Basis(Take.rotation_of(mid)).x
            anchor = subject + side*14.0 + Vector3.UP*5.0
        if not sight.clear(subject,anchor):
            anchor = subject*2.0-anchor + Vector3.UP*10.0 if road is NitroParkTrack                 else Vector3(centre.x-offset.x, float(at.y)+6.0, centre.y-offset.y)
        starts.append(t)
        anchors.append(anchor)
        cuts.append(AUTO_LIBRARY[slot % AUTO_LIBRARY.size()])
        if slot + 1 == shot_count:
            break
        var left := shot_count-slot
        var remaining := take.duration()-t
        var shortest := maxf(3.0,remaining-5.8*(left-1))
        var longest := minf(5.8,remaining-3.0*(left-1))
        var dwell := clampf(remaining/left, shortest, longest)
        # Prefer rhythm near changes in drift and hold an impact through its peak.
        var best := dwell
        var best_score := -INF
        for step in range(-3,4):
            var candidate := clampf(dwell + step*0.2,shortest,longest)
            var outgoing := take.sample(t+candidate-0.26)[Take.DRIFT]
            var incoming := take.sample(t+candidate+0.26)[Take.DRIFT]
            var score := absf(outgoing-incoming) - absf(outgoing)*0.30 - absf(step)*1.75
            if score > best_score:
                best = candidate
                best_score = score
        var hit := Take.upper(take.impacts,2,t+best-0.35)*2
        if hit < take.impacts.size() and take.impacts[hit] <= t+best+0.15:
            best = clampf(take.impacts[hit]-t+0.5,shortest,longest)
        t += best
    _check_through(0)

func _check_through(last_slot: int) -> void:
    # A single obstructed doorway in the middle of a cut can cause two
    # visible jumps. Check the recorded pose cadence over the entire shot.
    while checked_slots <= last_slot:
        var slot := checked_slots
        var start := starts[slot]
        var end := starts[slot+1] if slot+1 < cuts.size() else take.duration()
        var prior := cuts[slot-1] if slot > 0 else -1
        var preferred := cuts[slot]
        cuts[slot] = preferred
        var fallbacks := [AERIAL, HIGH_REAR, REAR_HERO, SIDE_PROFILE, GRAPHIC, TRACKSIDE, DRONE, FRONT_ATTACK, FRONT_DRONE]
        for candidate in [preferred]+fallbacks:
            if candidate == prior or (prior in [FRONT_ATTACK, FRONT_DRONE] and candidate in [FRONT_ATTACK, FRONT_DRONE]):
                continue
            mode = candidate
            var clear_shot := true
            var steps := maxi(1, ceili((end-start)*Take.HZ))
            for step in range(steps+1):
                # Stay on this side of the cut when checking its final pose.
                var probe := lerpf(start, end-0.0001, float(step)/steps)
                var row := take.sample(probe)
                frame(probe,row)
                if active != candidate or used_fallback or not _fits_car(row):
                    clear_shot = false
                    break
            if clear_shot:
                cuts[slot] = candidate
                break
        checked_slots += 1
    mode = AUTO

## Keep the currently displayed frame while validating intervening AUTO cuts.
## One slot per tick bounds the work after releasing the timeline thumb.
func prepare_seek(seconds: float) -> bool:
    if mode != AUTO or frame_locked:
        return true
    var slot := clampi(starts.bsearch(seconds,false)-1,0,cuts.size()-1)
    var next := mini(slot+1,cuts.size()-1)
    var through := next if seconds >= (starts[slot]+starts[next])*0.5 else slot
    if checked_slots > through:
        return true
    var pose := camera.global_transform
    var projection := camera.projection
    var fov := camera.fov
    var size := camera.size
    var near := camera.near
    var previous_active := active
    var previous_fallback := used_fallback
    _check_through(checked_slots)
    camera.global_transform = pose
    camera.projection = projection
    camera.fov = fov
    camera.size = size
    camera.near = near
    active = previous_active
    used_fallback = previous_fallback
    return checked_slots > through

func frame(seconds: float, row: PackedFloat32Array, editing := false) -> void:
    if frame_locked:
        camera.global_transform = locked_transform
        camera.projection = locked_projection
        camera.fov = locked_fov
        camera.size = locked_size
        return
    var slot := clampi(starts.bsearch(seconds, false)-1, 0, cuts.size()-1)
    if mode == AUTO and not editing:
        # Resolve in chronological order, including on a backward/forward seek.
        # Prepare the next shot midway through this one to keep cuts themselves cheap.
        var next := mini(slot + 1, cuts.size() - 1)
        var through := next if seconds >= (starts[slot]+starts[next])*0.5 else slot
        if through >= checked_slots:
            _check_through(through)
    var car := Transform3D(Basis(Take.rotation_of(row)), Take.position_of(row))
    var subject := car * Vector3(0,0.95,0)
    var focus := subject
    used_fallback = false
    if editing:
        _edit_pose(car)
        return
    camera.projection = Camera3D.PROJECTION_PERSPECTIVE
    camera.near = 0.12
    camera.fov = 50.0
    if mode == CUSTOM:
        camera.projection = custom_projection
        camera.size = custom_size
        camera.fov = custom_fov
        var authored := car * custom_pose if relative else custom_pose
        if relative and not sight.clear(focus,authored.origin):
            authored.origin = _safe_eye(focus,authored.origin,car.basis.z)
        camera.global_transform = authored
        active = CUSTOM
        return
    active = cuts[slot] if mode == AUTO else mode
    var eye := Vector3.ZERO
    var composition := Vector2.ZERO
    var aspect := camera.get_viewport().get_visible_rect().size.aspect()
    var speed := clampf(row[Take.SPEED]/120.0,0.0,1.0)
    var side := car.basis.x
    var back := car.basis.z
    match active:
        DRONE, FRONT_DRONE:
            var flight = drone if active == DRONE else front_drone
            if flight.offsets.is_empty():
                flight.plan(take,active == FRONT_DRONE)
            used_fallback = flight.frame(take,seconds,subject,camera,sight)
            return
        AERIAL:
            eye = car * Vector3(13, 24, 29)
            focus = car * Vector3(0, 0.6, -5.5)
            composition = Vector2(0.02,0.14)
            camera.fov = 47
        FRONT_ATTACK:
            eye = car * Vector3(1.4, 2.35, -12.7)
            focus = car * Vector3(0, 0.86, -0.3)
            composition = Vector2(0.12,-0.16)
            camera.fov = 56
        SIDE_PROFILE:
            eye = car * Vector3(-12.9, 2.05, 0.18)
            focus = car * Vector3(0, 0.92, -0.8)
            composition = Vector2(-0.035,0.08)
            camera.fov = 52
        HIGH_REAR:
            eye = car * Vector3(7.4, 7.2, 8.8)
            focus = car * Vector3(0, 0.9, -1.8)
            composition = Vector2(0.04,0.13)
            camera.fov = 54
        GRAPHIC:
            eye = car.origin + Vector3.UP * 43 - back * 4.95
            focus = car.origin - back * 5.0
            camera.projection = Camera3D.PROJECTION_ORTHOGONAL
            camera.size = lerpf(23.0, 31.0, speed)
        REAR_HERO:
            eye = car * Vector3(0.22, 2.5, 7.0)
            focus = car * Vector3(0, 0.83, -0.6)
            composition = Vector2(0.0,0.12)
            camera.fov = 52
        WIDE:
            eye = focus + side*10 + back*17 + Vector3.UP*19
            camera.fov = 48
        TRACKSIDE:
            eye = anchors[slot]
            camera.fov = clampf(35.0+110.0/maxf(4.0,eye.distance_to(focus)),36,65)
        ORBIT:
            var angle := 0.45*sin(seconds*0.44)
            eye = focus+side*cos(angle)*7.5+back*sin(angle)*7.5+Vector3.UP*1.65
        LOW:
            eye = car * Vector3(0.4,1.3,6.5)
            camera.fov = 64
        WHEEL:
            focus = car * Vector3(-0.93,0.48,-1.20)
            eye = car * Vector3(-3.0,0.72,-0.34)
            camera.fov = 55
        BUMPER:
            focus = car * Vector3(0,0.75,2.15)
            eye = car * Vector3(1.8,0.82,4.7)
        TOP:
            eye = car.origin + back*31 + Vector3.UP*76
            focus -= back*5
            camera.projection = Camera3D.PROJECTION_ORTHOGONAL
            camera.size = lerpf(72.0,96.0,speed)
        CHASE, CLOSE:
            var close := active == CLOSE
            eye = car.origin+back*lerpf(9.5 if close else 13.5,14 if close else 19,speed)+Vector3.UP*lerpf(5.5 if close else 7.0,7.5 if close else 9.5,speed)
            focus -= back*(6.0 if close else 8.0)
            camera.fov = lerpf(69 if close else 75.5,77 if close else 83.5,speed*speed)
    if active in [WHEEL, BUMPER]:
        subject = focus
    if not sight.clear(subject,eye):
        used_fallback = true
        # Rise over a wall or hillside, then shorten inside a tunnel.
        focus = car * Vector3(0,0.95,0)
        active = WIDE
        camera.projection = Camera3D.PROJECTION_PERSPECTIVE
        for lift in [12.0,7.0,4.0,2.0,1.0]:
            eye = focus+Vector3.UP*lift+back*(lift*0.35)
            if sight.clear(focus,eye):
                break
    elif not composition.is_zero_approx():
        focus = Framing.aim(eye,focus,camera.fov,aspect,composition)
    var up := (-back).rotated(Vector3.UP,deg_to_rad(23.0)) if active == GRAPHIC else Vector3.UP
    camera.look_at_from_position(eye,focus,up)

func _fits_car(row: PackedFloat32Array) -> bool:
    var viewport := camera.get_viewport().get_visible_rect().size
    var margin := Rect2(viewport*0.04,viewport*0.92)
    var car := Transform3D(Basis(Take.rotation_of(row)), Take.position_of(row))
    var scale := clampf(float(take.meta.get("scale",1.0)),0.5,2.0)
    for x in [-1.05,1.05]:
        for z in [-2.25,2.25]:
            for y in [0.15,1.35]:
                var corner := car * (Vector3(x,y,z)*scale)
                if camera.is_position_behind(corner) or not margin.has_point(camera.unproject_position(corner)):
                    return false
    return true

func select_mode(id: int) -> void:
    frame_locked = false
    mode = id

func freeze_frame() -> void:
    locked_transform = camera.global_transform
    locked_projection = camera.projection
    locked_fov = camera.fov
    locked_size = camera.size
    frame_locked = true

func cycle(seconds: float, row: PackedFloat32Array) -> void:
    var start := active if mode == AUTO else mode
    var index := AUTO_LIBRARY.find(start)
    for i in AUTO_LIBRARY.size():
        select_mode(AUTO_LIBRARY[(index+1+i) % AUTO_LIBRARY.size()])
        frame(seconds,row)
        if active == mode:
            return

func begin_edit(car: Transform3D) -> void:
    saved_mode = mode
    var direction := -camera.global_basis.z
    distance = clampf((car.origin-camera.global_position).dot(direction),1.5,95.0)
    pivot = camera.global_position + direction*distance
    var off := -direction
    pitch = asin(clampf(off.y,-1.0,1.0))
    yaw = atan2(off.x,off.z)
    var up := Vector3.FORWARD if absf(direction.y) > 0.995 else Vector3.UP
    var base := Basis.looking_at(direction, up)
    roll = atan2(camera.global_basis.x.dot(base.y),camera.global_basis.x.dot(base.x))

func orbit(delta: Vector2) -> void:
    yaw -= delta.x*0.006
    pitch = clampf(pitch+delta.y*0.006,-0.12,1.51)

func pan(delta: Vector2, centre: Vector3, view_height: float) -> void:
    pivot += (-camera.global_basis.x*delta.x+camera.global_basis.y*delta.y)*distance/maxf(view_height,1.0)
    pivot = centre+(pivot-centre).limit_length(35.0)

func dolly(ratio: float) -> void:
    if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
        camera.size = clampf(camera.size*ratio,1.0,150.0)
    else:
        distance = clampf(distance*ratio,1.5,95.0)

func _edit_pose(car: Transform3D) -> void:
    var target := pivot
    var off := Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
    var eye := target+off*distance
    if not sight.clear(car.origin+Vector3.UP,eye):
        eye = _safe_eye(car.origin+Vector3.UP,eye,car.basis.z)
    if eye.distance_squared_to(target)>0.001:
        var view := (target-eye).normalized()
        var up := Vector3.FORWARD if absf(view.y) > 0.995 else Vector3.UP
        camera.look_at_from_position(eye,target,up)
        camera.rotate_object_local(Vector3.BACK,roll)

func _safe_eye(focus: Vector3, desired: Vector3, back: Vector3) -> Vector3:
    for i in range(9,0,-1):
        var candidate := focus.lerp(desired,i/10.0)
        if sight.clear(focus,candidate):
            return candidate
    # Inside a confined structure, lift to a short view along the car's roof.
    return focus + Vector3.UP*0.8 + back*0.45

func apply_edit(car: Transform3D, follow: bool) -> void:
    relative = follow
    custom_pose = car.affine_inverse()*camera.global_transform if follow else camera.global_transform
    custom_projection = camera.projection
    custom_size = camera.size
    custom_fov = camera.fov
    has_custom = true
    mode = CUSTOM
