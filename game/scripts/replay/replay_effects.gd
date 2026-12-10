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
const WinterFX = preload("res://scripts/winter/winter_fx.gd")
var snow: WinterFX
var lighting
var mark_cursor := 0
var snow_cursor := 0
var snow_checkpoints: Array[Dictionary] = []
var checkpoint_bytes := 0
const CHECKPOINT_EVENTS := 2400  # approximately 30 s at four wheels / 20 Hz
const CACHE_BYTES := 6 * 1024 * 1024
var track: NitroDriftTrack
var take: Take

func setup(road: NitroDriftTrack, data: Take, race_lighting = null) -> void:
    track = road
    take = data
    add_child(ribbons)
    if track is NitroParkTrack:
        ribbons.cache_park_surface(track)
    lighting = race_lighting
    if lighting != null and lighting.winter != null:
        ribbons.snow_tracks = true
        snow = WinterFX.new()
        add_child(snow)
        snow.setup(lighting.winter,lighting.snow_quality())
        return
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
    if take.dynamic_snow and snow != null:
        _dynamic(seconds,seek)
        return
    if snow != null:
        _legacy_snow(seconds,seek)
    else:
        smoke_at(seconds,ground)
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

func _legacy_snow(seconds: float, seek: bool) -> void:
    var slot := floori((seconds+0.000001)*WinterFX.HZ)
    var first := snow.previous_slot+1
    if seek or slot < snow.previous_slot or slot-first >= WinterFX.HISTORY:
        snow.clear_spray()
        first = maxi(0,slot-WinterFX.HISTORY+1)
    for i in range(first,slot+1):
        var row := take.sample(float(i)/WinterFX.HZ)
        var intensity := float((int(row[Take.FLAGS]) >> Take.POWDER_SHIFT) & 255)/255.0
        var pose := Transform3D(Basis(Take.rotation_of(row)),Take.position_of(row))
        snow.stamp(i,pose,intensity,row[Take.DRIFT])
    snow.powder_clock(seconds)
    snow.weather(Take.position_of(take.sample(seconds)),seconds+float(take.meta.get("snow_phase",0.0)),lighting.snow_quality())

func _dynamic(seconds: float, seek: bool) -> void:
    var world = lighting.winter
    var events := take.snow_events
    var usec := roundi(seconds*1000000.0)
    if seconds >= take.duration():
        usec += 32
    var end := Take.Journal.upper(events,usec)
    var slot := floori((seconds+0.000001)*WinterFX.HZ)
    var old_cursor := snow_cursor
    if end < snow_cursor or (seek and end-snow_cursor >= CHECKPOINT_EVENTS):
        # A checkpoint is CPU state after exactly 'index' strokes. GPU residency
        # and the camera never enter the replay stream.
        var nearest := {}
        for entry in snow_checkpoints:
            if entry.index <= end and entry.index > nearest.get("index",0):
                nearest = entry
        if not nearest.is_empty() and (end < snow_cursor or nearest.index > snow_cursor):
            world.snow_map.restore(nearest.snapshot)
            snow_cursor = nearest.index
        elif end < snow_cursor:
            world.snow_map.reset()
            snow_cursor = 0
    while snow_cursor < end:
        var offset := snow_cursor*Take.Journal.TIMED_ROW
        world.snow_map.apply_stamp(Take.Journal.stamp_at(events,offset+4))
        snow_cursor += 1
        if snow_cursor % CHECKPOINT_EVENTS == 0:
            _checkpoint(world.snow_map)
    var birth_start := maxi(0,slot-WinterFX.CONTACT_HISTORY+1)
    var first := old_cursor
    if seek or end < old_cursor:
        snow.clear_spray()
        first = Take.Journal.upper(events,ceili(birth_start*1000000.0/WinterFX.HZ)-1)
    for index in range(first,end):
        var offset := index*Take.Journal.TIMED_ROW
        var born := int(events.decode_u32(offset))*WinterFX.HZ/1000000
        if born >= birth_start:
            Take.Journal.apply_fx(snow,born,events,offset+4,Take.Journal.stamp_at(events,offset+4))
    var position := Take.position_of(take.sample(seconds))
    snow.powder_clock(seconds)
    snow.weather(position,seconds+float(take.meta.get("snow_phase",0.0)),lighting.snow_quality())

func _checkpoint(snow_map) -> void:
    for entry in snow_checkpoints:
        if entry.index == snow_cursor:
            return
    var snapshot: Dictionary = snow_map.snapshot(true)
    var size := 0
    for encoded in snapshot.chunks.values():
        size += encoded.size()+32
    for encoded in snapshot.profiles.values():
        size += encoded.size()+32
    if size > CACHE_BYTES:
        return
    while not snow_checkpoints.is_empty() and (snow_checkpoints.size() >= 8 or checkpoint_bytes+size > CACHE_BYTES):
        var oldest: Dictionary = snow_checkpoints.pop_front()
        checkpoint_bytes -= int(oldest.bytes)
    snow_checkpoints.append({"index":snow_cursor,"snapshot":snapshot,"bytes":size})
    checkpoint_bytes += size
