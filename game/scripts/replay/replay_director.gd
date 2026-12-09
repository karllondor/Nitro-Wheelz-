extends RefCounted
const Take = preload("replay_take.gd")
const Sightlines = preload("replay_sightlines.gd")
enum {DRONE, TRACKSIDE, ORBIT, LOW, WHEEL, TOP, CHASE, CLOSE, BUMPER, AUTO, CUSTOM}
const NAMES := ["Drone wide", "Trackside approach / follow", "Side / Orbit", "Low chase",
    "Wheel detail", "TOP-DOWN", "CHASE", "CHASE CLOSE", "Bumper detail", "AUTO", "Manual"]
var camera: Camera3D
var track: NitroDriftTrack
var take: Take
var sight := Sightlines.new()
var starts := PackedFloat32Array()
var cuts := PackedInt32Array()
var checked_slots := 0
var anchors := PackedVector3Array()
var mode := AUTO
var active := DRONE
var used_fallback := false
var custom_pose := Transform3D.IDENTITY
var relative := true
var has_custom := false
var pivot := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var distance := 12.0
var saved_mode := AUTO

func setup(cam: Camera3D, road: NitroDriftTrack, data: Take) -> void:
    camera = cam
    track = road
    take = data
    sight.build(road)
    var t := 0.0
    var recent := -1
    var previous := -1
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
            # The pad has no racing line. Place the trackside camera relative
            # to the recorded car instead of the synthetic centreline stub.
            centre = Vector2(subject.x,subject.z)
            var side := Take.rotation_of(mid)*Vector3.RIGHT
            offset = Vector2(side.x,side.z)*13.0
            anchor = subject+Vector3(offset.x,3.2,offset.y)
        if not sight.clear(subject,anchor):
            anchor = Vector3(centre.x-offset.x, float(at.y)+6.0, centre.y-offset.y)
        var order := [DRONE, TRACKSIDE, ORBIT, LOW, WHEEL, CHASE, BUMPER]
        var shot: int = order[starts.size() % order.size()]
        if absf(bend)>0.27 and TRACKSIDE not in [recent,previous]:
            shot = TRACKSIDE
        elif absf(mid[Take.DRIFT])>20.0 and ORBIT not in [recent,previous]:
            shot = ORBIT
        for step in order.size():
            if shot != previous and (shot != TRACKSIDE or sight.clear(subject,anchor)):
                break
            shot = order[(order.find(shot)+1)%order.size()]
        starts.append(t)
        anchors.append(anchor)
        cuts.append(shot)
        recent = previous
        previous = shot
        # Hold a high-angle drift or a recorded impact through its peak.
        var left := shot_count-slot
        var remaining := take.duration()-t
        var dwell := remaining/left + 0.45*(minf(1.0,absf(bend)*2.0)-0.5)
        var hit := Take.upper(take.impacts,2,t+dwell-0.35)*2
        if hit < take.impacts.size() and take.impacts[hit] <= t+dwell+0.15:
            dwell = minf(5.0,take.impacts[hit]-t+0.5)
        t += clampf(dwell,maxf(3.0,remaining-5.0*(left-1)),minf(5.0,remaining-3.0*(left-1)))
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
        cuts[slot] = DRONE
        for candidate in [preferred, ORBIT, LOW, CHASE, DRONE, BUMPER]:
            if candidate == prior:
                continue
            mode = candidate
            var clear_shot := true
            var steps := maxi(1, ceili((end-start)*Take.HZ))
            for step in range(steps+1):
                # Stay on this side of the cut when checking its final pose.
                var probe := lerpf(start, end-0.0001, float(step)/steps)
                frame(probe, take.sample(probe))
                if active != candidate or used_fallback:
                    clear_shot = false
                    break
            if clear_shot:
                cuts[slot] = candidate
                break
        checked_slots += 1
    mode = AUTO

func frame(seconds: float, row: PackedFloat32Array, editing := false) -> void:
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
    camera.projection = Camera3D.PROJECTION_PERSPECTIVE
    camera.near = 0.12
    camera.fov = 50.0
    if editing:
        _edit_pose(car)
        if camera.attributes is CameraAttributesPractical:
            preload("photo_lens.gd").focus(camera, subject)
        return
    if mode == CUSTOM:
        var authored := car * custom_pose if relative else custom_pose
        if relative and not sight.clear(focus,authored.origin):
            authored.origin = _safe_eye(focus,authored.origin,car.basis.z)
        camera.global_transform = authored
        active = CUSTOM
        return
    active = cuts[slot] if mode == AUTO else mode
    var eye := Vector3.ZERO
    var speed := clampf(row[Take.SPEED]/120.0,0.0,1.0)
    var side := car.basis.x
    var back := car.basis.z
    match active:
        DRONE:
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
        active = DRONE
        camera.projection = Camera3D.PROJECTION_PERSPECTIVE
        for lift in [12.0,7.0,4.0,2.0,1.0]:
            eye = focus+Vector3.UP*lift+back*(lift*0.35)
            if sight.clear(focus,eye):
                break
    camera.look_at_from_position(eye,focus,Vector3.UP)

func cycle(seconds: float, row: PackedFloat32Array) -> void:
    var start := active if mode == AUTO else mode
    if start == BUMPER:
        start = WHEEL
    if start >= AUTO:
        start = -1
    for i in 8:
        mode = posmod(start+1+i,8)
        frame(seconds,row)
        if active == mode:
            return

func begin_edit(car: Transform3D) -> void:
    saved_mode = mode
    var direction := -camera.global_basis.z
    distance = clampf((car.origin-camera.global_position).dot(direction),1.5,65.0)
    pivot = camera.global_position + direction*distance
    var off := -direction
    pitch = clampf(asin(off.y),-0.1,1.51)
    yaw = atan2(off.x,off.z)

func orbit(delta: Vector2) -> void:
    yaw -= delta.x*0.006
    pitch = clampf(pitch+delta.y*0.006,-0.12,1.51)

func pan(delta: Vector2, centre: Vector3, view_height: float) -> void:
    pivot += (-camera.global_basis.x*delta.x+camera.global_basis.y*delta.y)*distance/maxf(view_height,1.0)
    pivot = centre+(pivot-centre).limit_length(35.0)

func dolly(ratio: float) -> void:
    distance = clampf(distance*ratio,1.5,65.0)

func _edit_pose(car: Transform3D) -> void:
    var target := pivot
    var off := Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
    var eye := target+off*distance
    if not sight.clear(car.origin+Vector3.UP,eye):
        eye = _safe_eye(car.origin+Vector3.UP,eye,car.basis.z)
    if eye.distance_squared_to(target)>0.001:
        camera.look_at_from_position(eye,target,Vector3.UP)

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
    has_custom = true
    mode = CUSTOM
