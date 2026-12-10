extends Node3D
const Take = preload("replay_take.gd")
const Ribbons = preload("res://scripts/race/tyre_mark_ribbons.gd")
const Smoke = preload("res://scripts/race/tyre_smoke.gd")
const Ground = preload("res://scripts/vehicles/wheel_ground_contact.gd")
const SMOKE_HZ := 120
var emitters: Array[CPUParticles3D] = []
var edges := PackedFloat32Array()
var starts := PackedInt32Array()
var clock := -1
var epoch := -1
var ribbons := Ribbons.new()
var mark_cursor := 0
var track: NitroDriftTrack
var take: Take

func setup(road: NitroDriftTrack, data: Take) -> void:
    track = road
    take = data
    add_child(ribbons)
    if track is NitroParkTrack:
        ribbons.cache_park_surface(track)
    emitters = Smoke.create_pair(self)
    for emitter in emitters:
        emitter.speed_scale = 0 # Pause and transport own every simulation step.
    edges = take.smoke_edges.duplicate()
    if edges.is_empty():
        var on := false
        for i in range(0, take.frames.size(), Take.WIDTH):
            var emitting := (int(take.frames[i+Take.FLAGS]) & Take.SMOKE) != 0
            if on != emitting:
                edges.append(take.frames[i])
                on = emitting
    for i in range(0, edges.size(), 2):
        if i == 0 or edges[i] - edges[i-1] >= emitters[0].lifetime:
            starts.append(roundi(edges[i]*SMOKE_HZ))

func display(seconds: float, seek: bool, ground: Ground) -> void:
    smoke_at(seconds, ground)
    var end := Take.upper(take.marks, Take.MARK_WIDTH, seconds)
    if seek or end < mark_cursor:
        ribbons.clear_marks()
        mark_cursor = maxi(0,end-Ribbons.PAIRS_PER_CHUNK*Ribbons.MAX_CHUNKS-1)
    while mark_cursor < end:
        var i := mark_cursor*Take.MARK_WIDTH
        if take.marks[i+1] != 0:
            ribbons.break_stroke()
        var segment := clampi(int(take.marks[i+2]),0,track.centerline.size()-1)
        ribbons.sample_pair(track,track is NitroParkTrack,segment,Vector2(take.marks[i+3],take.marks[i+4]),
            Vector2(take.marks[i+5],take.marks[i+6]))
        mark_cursor += 1

## Native CPU particles share the live mesh, colour ramp, depth mode and
## dynamics. Advance them at the historical rear hubs, including on seek.
func smoke_at(seconds: float, ground: Ground, rebuild := false) -> void:
    if emitters.is_empty():
        return
    var target := roundi(seconds * SMOKE_HZ)
    var idx := starts.bsearch(target, false) - 1
    var edge := Take.upper(edges, 1, seconds + 0.000001)
    var life := roundi(emitters[0].lifetime * SMOKE_HZ)
    var visible_tail := edge > 0 and (edge % 2 == 1 or seconds - edges[edge-1] < emitters[0].lifetime)
    if idx < 0 or not visible_tail:
        for emitter in emitters:
            emitter.hide()
        epoch = -1
        clock = target
        return
    var start := starts[idx]
    if rebuild or start != epoch or target < clock or target - clock > life:
        # Birth phases repeat every lifetime. Skip complete expired cycles
        # while retaining their contribution to Godot's per-particle seed.
        var cycles := maxi(0, (target - start - life) / life)
        clock = start + cycles * life - 1
        epoch = start
        for i in emitters.size():
            var emitter := emitters[i]
            emitter.show()
            emitter.seed = (9749 if i == 0 else 3251) + cycles * emitter.amount
            emitter.restart(true)
            emitter.set_process_internal(false)
    while clock < target:
        clock += 1
        var t := float(clock) / SMOKE_HZ
        var on := Take.upper(edges, 1, t + 0.000001) % 2 == 1
        if on:
            var row := take.sample(t)
            ground.car.position = Take.position_of(row)
            ground.car.quaternion = Take.rotation_of(row)
            if not track is NitroParkTrack:
                ground.fit(track)
        for i in emitters.size():
            var emitter := emitters[i]
            if on:
                emitter.global_transform = Transform3D(ground.car.global_basis, ground.rear[i].global_position)
            Smoke.advance(emitter, on, 1.0 / SMOKE_HZ)
