extends RefCounted
## Filter against the take's sample clock. Pausing, seeking backwards and
## AUTO scouting all evaluate the same flight without advancing a live filter.
const Take = preload("replay_take.gd")
var offsets := PackedVector3Array()
var leads := PackedVector3Array()
var banks := PackedFloat32Array()

func plan(take: Take) -> void:
    var heading := 0.0
    var side := 0.0
    var latch := 0
    var last := Vector3.ZERO
    var offset := Vector3.ZERO
    var lead := Vector3.ZERO
    var bank := 0.0
    var row := take.frames
    for i in range(0, row.size(), Take.WIDTH):
        var t := row[i]
        var pose := Take.position_of(row, i)
        var body := Basis(Take.rotation_of(row, i))
        var cut := i == 0 or (int(row[i+Take.FLAGS]) & Take.CUT) != 0
        var dt := 0.0 if i == 0 else t - row[i-Take.WIDTH]
        var v := (pose-last) / maxf(dt,0.001)
        v.y = 0
        var speed := 0.0 if cut else v.length()
        var forward := -body.z
        var nose := atan2(forward.x, forward.z)
        if cut:
            heading = nose
            side = 0
            latch = 0
        var yaw := atan2(v.x, v.z) if speed > 0.8 else heading
        var turn := angle_difference(heading, yaw)
        heading += clampf(turn, -2.5, 2.5) * (1.0-exp(-3.0*dt))
        var travel := Vector3(sin(heading), 0, cos(heading))
        var drift := row[i+Take.DRIFT] if speed > 1.0 else 0.0
        if absf(drift) >= 9.0:
            latch = int(signf(drift))
        elif drift*latch <= 4.0:
            latch = 0
        var demand := -latch * smoothstep(4.0, 38.0, absf(drift))
        side = lerpf(side, demand, 1.0-exp(-3.4*dt))
        var pace := smoothstep(0.0, 30.0, speed)
        var hover := 0.15*sin(t*1.23) + 0.08*sin(t*0.67)
        var trailing := 8.7 + pace*4.1 - absf(side)*2.2 + 0.6*sin(t*0.49)
        var target := -travel*trailing + body.x*side*7.0
        target.y += 2.4 + 1.9*pace + 1.4*absf(side) + hover
        var desired_lead := travel * (1.9*pace) + forward*0.25
        var desired_bank := clampf(-turn*0.09 + side*0.04, -0.10, 0.10)
        offset = target if cut else offset.lerp(target, 1.0-exp(-4.0*dt))
        lead = desired_lead if cut else lead.lerp(desired_lead, 1.0-exp(-3.0*dt))
        bank = 0.0 if cut else lerpf(bank, desired_bank, 1.0-exp(-2.5*dt))
        offsets.append(offset)
        leads.append(lead)
        banks.append(bank)
        last = pose

func frame(take: Take, seconds: float, subject: Vector3, cam: Camera3D, sight) -> bool:
    var i := maxi(0, Take.upper(take.frames, Take.WIDTH, seconds)-1)
    var j := mini(i+1, offsets.size()-1)
    var w := 0.0
    if j != i and not (int(take.frames[j*Take.WIDTH+Take.FLAGS]) & Take.CUT):
        w = clampf(inverse_lerp(take.frames[i*Take.WIDTH], take.frames[j*Take.WIDTH], seconds), 0, 1)
    var offset := offsets[i].lerp(offsets[j], w)
    var focus := subject + leads[i].lerp(leads[j], w)
    var portrait := cam.get_viewport().get_visible_rect().size.aspect() < 0.8
    if portrait:
        offset *= 1.18
    var desired := subject + offset
    var eye: Vector3 = sight.drone_eye(subject, desired)
    var fraction := clampf(eye.distance_to(subject)/offset.length(),0.0,1.0)
    focus = subject.lerp(focus, fraction)
    cam.fov = 64 if portrait else 57
    var view := (focus-eye).normalized()
    var up := Vector3.FORWARD if absf(view.y) > 0.995 else Vector3.UP
    cam.look_at_from_position(eye, focus, up)
    cam.rotate_object_local(Vector3.BACK, lerpf(banks[i],banks[j],w)*fraction)
    return fraction < 0.999
