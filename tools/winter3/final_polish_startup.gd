extends "res://tests/winter2_capture.gd"
## Bounded initial-drive comparison with the same four-wheel input path.
var _started := 0

func run() -> void:
    _started = Time.get_ticks_usec()
    await super.run()

func motion() -> void:
    var world: Object = race.race_environment.winter
    fixed_phase(1)
    # Start on a repeatable straight with ordinary 120 Hz wheel inputs.
    place(0.0,0.0)
    view_at(0.0,true)
    var warmed: bool = race.has_method("prepare_winter_render")
    report["scene_setup_ms"] = (Time.get_ticks_usec()-_started)/1000.0
    if warmed:
        var stages: Dictionary = await race.prepare_winter_render()
        report["preparation"] = stages
        var prepared: Dictionary = world.atlas.stats()
        bad = bad or int(prepared.allocated_pages) == 0 or int(world.snow_map.stats().chunks) != 0
        bad = bad or int(race.winter_fx.contact_stats().active) != 0
    report["time_to_control_ms"] = (Time.get_ticks_usec()-_started)/1000.0
    var frames := PackedFloat64Array()
    var atlas_ms := PackedFloat64Array()
    var first_contact_ms := -1.0
    var first_upload_ms := -1.0
    var first_contact_tick := -1
    Input.action_press("throttle",0.88)
    for i in 24:
        await process_frame
        var began := Time.get_ticks_usec()
        for step in 5:
            var tick_started := Time.get_ticks_usec()
            race._physics_process(STEP)
            var batch = race.winter_fx.contact_batches.get(0)
            if first_contact_tick < 0 and batch != null and batch.newest_slot >= 0:
                first_contact_tick = i*5+step
                first_contact_ms = (Time.get_ticks_usec()-tick_started)/1000.0
        var upload_started := Time.get_ticks_usec()
        var before_uploads: int = world.atlas.uploads
        race._process(STEP*5)
        var upload_ms := (Time.get_ticks_usec()-upload_started)/1000.0
        atlas_ms.append(upload_ms)
        if first_upload_ms < 0 and world.atlas.uploads > before_uploads:
            first_upload_ms = upload_ms
        await RenderingServer.frame_post_draw
        RenderingServer.force_sync()
        frames.append((Time.get_ticks_usec()-began)/1000.0)
    Input.action_release("throttle")
    report["frames"] = summarize(frames)
    report["atlas_and_camera"] = summarize(atlas_ms)
    report["first_contact_ms"] = first_contact_ms
    report["first_contact_tick"] = first_contact_tick
    report["first_upload_ms"] = first_upload_ms
    report["canonical_sha256"] = state_digest()
    report["atlas"] = world.atlas.stats()
    bad = bad or first_contact_tick < 0 or first_upload_ms < 0
