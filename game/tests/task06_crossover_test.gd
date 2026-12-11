extends SceneTree
const Lab = preload("res://scripts/world/multilevel/crossover_lab.gd")
const Adapter = preload("res://scripts/world/multilevel/track_adapter.gd")
const OldTrack = preload("res://scripts/world/drift_track.gd")
const Store = preload("res://scripts/world/player_track_store.gd")
var failures: Array[String] = []
var lab: Lab
var route: Adapter.Route
var adapter: Adapter

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, description: String) -> void:
    if not ok and description not in failures:
        failures.append(description)
        printerr("FAIL: ", description)

func _run() -> void:
    lab = Lab.new()
    root.add_child(lab)
    lab.set_physics_process(false)
    await physics_frame
    await physics_frame
    adapter = lab.adapter
    route = adapter.route
    if route == null:
        printerr("FAIL: ", adapter.error)
        quit(1)
        return
    _saves()
    _sampling()
    _xz_control()
    _judge()
    _collisions()
    for reverse in [false, true]:
        _driving(reverse)
    if failures.is_empty():
        print("PASS: two layers, matched surface/colliders, portals, wall impact, replay sweep, gates, drift scoring inputs, recovery, saves and four driven laps")
    lab.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)

func _saves() -> void:
    var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Lab.FIXTURE))
    var file := FileAccess.create_temp(FileAccess.READ_WRITE, "task06", ".json")
    file.store_string(JSON.stringify(saved))
    file.seek(0)
    var copy := Adapter.new()
    check(copy.configure(JSON.parse_string(file.get_as_text())) == OK, "layered file reload")
    check(copy.route.frame("high-deck", 0.5) == route.frame("high-deck", 0.5), "stable IDs and arc on reload")
    for fault in ["duplicate", "grade", "clearance", "layer", "version", "bad-coordinate"]:
        var bad := saved.duplicate(true)
        var nodes: Array = bad.multilevel.segments
        match fault:
            "duplicate": nodes[1].id = nodes[0].id
            "grade": nodes[1].at[1] = 100
            "clearance":
                for n in nodes:
                    if n.at[1] == 11: n.at[1] = 6
            "layer": nodes[1].layer = "lower"
            "version": bad.multilevel.version = 2
            "bad-coordinate": nodes[0].at[1] = "11"
        check(copy.configure(bad) == ERR_INVALID_DATA and copy.route == null, "reject " + fault)
    # Actual player library and production road sampler using an old, isolated
    # temporary save. Do not overwrite any user's slot, including on test retry.
    var path := "user://nitro_track_task06_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
    var bytes := FileAccess.get_file_as_bytes("res://tracks/benchmark_oval.json")
    var out := FileAccess.open(path, FileAccess.WRITE)
    out.store_buffer(bytes)
    out.close()
    var legacy := OldTrack.new()
    legacy.track_data_path = path
    legacy.with_props = false
    legacy.with_environment = false
    root.add_child(legacy)
    var data := Store.read(path)
    check(not data.is_empty() and copy.configure(data) == OK and copy.route == null, "legacy player save passes through")
    for index in range(0, legacy.centerline.size(), 3):
        var p := legacy.centerline[index]
        var sample := copy.sample(Vector3(p.x, 9, p.y), {}, 0, legacy)
        check(copy.race_info(sample) == legacy.sample_info(p) and is_equal_approx(legacy.height_from_info(sample), legacy.road_height_at(p)), "legacy height and progress")
    check(FileAccess.get_file_as_bytes(path) == bytes, "legacy bytes preserved")
    DirAccess.remove_absolute(path)
    legacy.queue_free()

func _sampling() -> void:
    var lower := adapter.sample(Vector3(0, 2, 0))
    var upper := adapter.sample(Vector3(0, 11, 0))
    check(lower.segment_id == "low-pass" and upper.segment_id == "high-deck", "cold XYZ acquisition")
    check(adapter.sample(upper.position, {"segment_id":"high-deck"}, 1).is_empty(), "incomplete previous contact")
    check(adapter.sample(upper.position, lower, 1).is_empty(), "continuity refuses a jump up")
    check(adapter.sample(lower.position, upper, 1).is_empty(), "continuity refuses a jump down")
    check(absf(route.arc_delta(upper.arc_m, lower.arc_m)) > 100, "crossing has distinct route arcs")
    var space := lab.get_world_3d().direct_space_state
    for span in route.spans:
        for t in [0.05, 0.38, 0.79, 0.95]:
            for offset in [-4.9, 0, 4.9]:
                var pose := route.frame(span.id, t, offset)
                var sample := adapter.sample(pose.position + Vector3.UP * 0.14)
                check(not sample.is_empty() and sample.segment_id == span.id and absf(sample.t - t) < 0.0001, "surface inversion " + span.id)
                var ray := PhysicsRayQueryParameters3D.create(pose.position + Vector3.UP, pose.position + Vector3.DOWN, Adapter.FLOOR_MASK)
                var hit := space.intersect_ray(ray)
                check(not hit.is_empty() and hit.position.distance_to(pose.position) < 0.005 and hit.normal.dot(pose.normal) > 0.999, "floor collision matches surface " + span.id)
                var cover := _ray(pose.position + Vector3.UP * 0.14, pose.position + Vector3.DOWN * 0.01, Adapter.TERRAIN_MASK)
                check(cover.is_empty(), "terrain clear of asphalt " + span.id)
    # Same XZ, distinct scoring frames and direction-aware judge input.
    for sample in [upper, lower]:
        var info := adapter.race_info(sample)
        var reverse := adapter.race_info(sample, -1)
        check(info.segment_id == sample.segment_id and is_equal_approx(info.progress, 1.0 - reverse.progress)
            and info.tangent.dot(reverse.tangent) < -0.99, "directional score frame")
    check(adapter.sample(Vector3(0, 6.5, 0)).is_empty(), "midair cannot attach")
    check(not route.resolve(route.frame("low-pass", 0.4, 6.25).position).on_road, "shoulder marked offroad")
    # An open end must not wrap across the missing closing span.
    var open := Adapter.new()
    check(open.configure({"multilevel":{"version":1, "closed":false, "half_width":4,
        "segments":[{"id":"a","layer":"one","at":[0,0,0]}, {"id":"b","layer":"one","at":[20,1,0]},
        {"at":[45,2,0]}]}}) == OK, "open route")
    check(open.route.resolve(Vector3(-1,0,0)).is_empty() and open.route.resolve(Vector3(45,2,0)).progress == 1.0, "open ends")

func _xz_control() -> void:
    # Feed the *same authored spans* to the existing XZ implementation.
    # It must choose one height for the shared XZ; this is the negative control.
    var old := OldTrack.new()
    for s in route.spans:
        old.centerline.append(Adapter.Route.xz(s.a))
        old.halfwidths.append(route.half_width)
        old.heights.append(s.a.y)
        old.arc_lengths.append(old.length_metres)
        old.length_metres += Adapter.Route.xz(s.b-s.a).length()
    check(is_equal_approx(old.road_height_at(Vector2.ZERO), 11.0), "legacy XZ reproduces lower-to-upper error")
    old.free()

func _judge() -> void:
    for reverse in [false, true]:
        for id in ["high-deck", "low-pass"]:
            lab.restart(reverse)
            var other := "low-pass" if id == "high-deck" else "high-deck"
            var direction := lab.run.direction
            for i in 120:
                var span: Dictionary = route.by_id[id]
                var t: float = 0.5 + direction * (i - 60) * 0.12 / span.length
                var sample := route.frame(id, t, direction * 2.5)
                lab.contact = sample
                var forward := Adapter.Route.xz(sample.tangent).normalized() * direction
                lab.model.position = Adapter.Route.xz(sample.position)
                lab.model.heading = atan2(forward.x, -forward.y)
                lab.model.velocity = forward * 8
                lab.model.drift_angle = 32
                lab.score_contact(1.0/60)
            check(lab.judge.claimed.has(id) and not lab.judge.claimed.has(other) and
                lab.scorer.pending_total() > 0, "judge awards only " + id + " direction " + str(direction))
            var points: float = lab.judge.technical
            for i in 6:
                lab.score_contact(1.0/60)
            check(lab.judge.technical == points, "no repeat zone at same arc")
    # Reversing over the start line cannot spend the final zones of lap one.
    lab.restart(false)
    lab.contact = route.frame("west-rise", 0.995)
    lab.run.advance(lab.contact)
    lab.score_contact(1.0/60)
    check(lab.judge.frontier < 0 and lab.run.passed == 0, "wrong-way seam preserves gates and judge")

func _ray(a: Vector3, b: Vector3, mask: int) -> Dictionary:
    return lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask))

func _collisions() -> void:
    for pair in [[Vector3(0,3,0), Vector3(0,13,0), "Deck underside"],
            [Vector3(0,3,-40), Vector3(0,12,-40), "Tunnel roof"],
            [Vector3(0,3,-40), Vector3(9,3,-40), "Tunnel walls"],
            [Vector3(0,11.25,0), Vector3(0,11.25,9), "Barrier"],  # half-height barrier (owner 2026-12-11)
            [Vector3(14.52,3,0), Vector3(14.52,3,9), "Supports"],
            [Vector3(5.8,3,-67), Vector3(5.8,3,-61.8), "Portals"]]:
        var hit := _ray(pair[0], pair[1], Adapter.SOLID_MASK)
        check(not hit.is_empty() and hit.collider.name == pair[2], "solid " + pair[2])
    var cap := _ray(Vector3(0,16,-42), Vector3(0,8,-42), Adapter.TERRAIN_MASK)
    check(not cap.is_empty() and cap.collider.name == "Tunnel hill", "landscape above tunnel")
    for x in [-1, 0, 1]:
        check(_ray(Vector3(x,3.5,-70), Vector3(x,3.5,15), Adapter.CAMERA_MASK).is_empty(), "car clearance along lower passage")
    var space := lab.get_world_3d().direct_space_state
    var pivot := Vector3(0, 3.38, -43)
    for target in [pivot + Vector3.UP * 15, pivot + Vector3.RIGHT * 10]:
        var shot := adapter.camera_path(space, pivot, target)
        check(not shot.clear and shot.usable and shot.eye.distance_to(pivot) > 1 and shot.eye.y < 7.0 and shot.eye.x < 5.3, "camera swept before shell")
    check(adapter.camera_path(space, pivot, pivot + Vector3.BACK * 8).clear, "clear tunnel camera")
    var hill_pivot := Vector3(10, 4, -45)
    check(not adapter.camera_path(space, hill_pivot, hill_pivot + Vector3.UP * 8).usable, "buried trackside shot rejected")
    var embedded := Vector3(0, 10.6, 0)
    check(not adapter.camera_path(space, embedded, embedded + Vector3.UP * 4).usable, "pivot inside slab rejected")
    var bridge_shot := adapter.camera_path(space, Vector3(0,3.4,0), Vector3(0,18,0))
    check(not bridge_shot.clear and bridge_shot.eye.y < 10, "bridge rejects overhead/trackside shot")
    lab.place(route.frame("high-deck", 0.5), 1)
    lab.model.heading = PI
    lab.model.velocity = Vector2(0, 18)
    var max_impact := 0.0
    for i in 60:
        lab.drive(1.0 / 60, 0, 0, 0, 0)
        max_impact = maxf(max_impact, lab.impact)
    check(max_impact > 2 and lab.body.position.z < 4 and lab.contact.segment_id == "high-deck", "whole car hit on upper barrier")
    lab.restart(false)
    lab.body.position = Vector3(50, -15, 80)
    lab.model.position = Vector2(50,80)
    lab.drive(1.0/60, 0,0,0,0)
    check(lab.contact == lab.run.checkpoint and lab.scorer.total == 0, "offroad recovery")

func _driving(reverse: bool) -> void:
    lab.restart(reverse)
    var dir := lab.run.direction
    var previous := lab.body.position
    var crossings := {}
    var respawned := {}
    var previous_gate := 0
    var ticks := 0
    while lab.run.lap < 3 and ticks < 30000:
        ticks += 1
        var target_arc := fposmod(lab.contact.arc_m + dir * 8, route.length_m)
        var aim := Vector2.ZERO
        for span in route.spans:
            if target_arc < span.arc + span.length:
                aim = Adapter.Route.xz(route.frame(span.id, (target_arc - span.arc) / span.length).position)
                break
        var error_angle := lab.model.forward().angle_to(aim - lab.model.position)
        var steer := clampf(error_angle * 1.8 - lab.model.yaw_rate * 0.3, -1, 1)
        var gas := clampf((8.0 - lab.model.speed_mps()) * 0.25, 0, 0.63)
        lab.drive(1.0 / 60, steer, gas, 0, 0)
        if lab.body.position.distance_to(previous) > 1:
            check(false, "vertical jump or unintended recovery at " + str(lab.contact.segment_id))
            break
        previous = lab.body.position
        if lab.contact.segment_id in ["low-pass", "high-deck", "stone-bore"]:
            crossings[lab.contact.segment_id] = true
        if lab.run.passed != previous_gate:
            var gate: Dictionary = lab.run.checkpoint
            if gate.segment_id in ["high-deck", "low-pass"] and not respawned.has(gate.segment_id):
                lab.recover()
                check(lab.contact.segment_id == gate.segment_id and lab.body.position == gate.position, "respawn on " + gate.segment_id)
                previous = lab.body.position
                respawned[gate.segment_id] = true
            previous_gate = lab.run.passed
    print("DRIVE direction=", dir, " ticks=", ticks, " laps=", lab.run.lap - 1,
        " gates=", lab.run.passed, " final=", lab.contact.segment_id)
    check(lab.run.lap == 3 and lab.run.passed == 10 and crossings.size() == 3 and respawned.size() == 2,
        "two driven laps and ordered gates in direction %d" % dir)
