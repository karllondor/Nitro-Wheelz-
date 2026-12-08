extends "res://tests/winter2_capture.gd"
## End-to-end envelope for a native visual update. The upper bound starts on
## entry to the first physics tick that changed a wheel stamp in this frame.
## Reuses the same Park, tree, materials and four tyre contact service.
func motion() -> void:
    fixed_phase(1)
    var since_entry := PackedFloat64Array()
    var since_return := PackedFloat64Array()
    var presentation := PackedFloat64Array()
    var mesh := PackedFloat64Array()
    var world = race.race_environment.winter
    for frame in 34:
        var start_us := 0
        var end_us := 0
        var previous: int = dynamic_map.stats().applied_stamps
        for tick in 6:
            place((frame*6+tick)*SPEED*STEP,0.24)
            var now := Time.get_ticks_usec()
            race._physics_process(STEP)
            var changed: int = dynamic_map.stats().applied_stamps
            if changed>previous and start_us==0:
                start_us=now
                end_us=Time.get_ticks_usec()
            previous=changed
        var before_us := Time.get_ticks_usec()
        var old_build: int = world.geometry.build_us if "geometry" in world else 0
        race._process(STEP*6)
        view_at(frame*SPEED*STEP*6)
        var elapsed_us := Time.get_ticks_usec()-before_us
        var build_us: int = world.geometry.build_us-old_build if "geometry" in world else 0
        await RenderingServer.frame_post_draw
        RenderingServer.force_sync()
        if frame>=6 and start_us>0:
            var done := Time.get_ticks_usec()
            since_entry.append((done-start_us)/1000.0)
            since_return.append((done-end_us)/1000.0)
            presentation.append(elapsed_us/1000.0)
            mesh.append(build_us/1000.0)
    bad = since_entry.size()<24
    if not bad:
        report["stamp_to_present_upper_ms"]=summarize(since_entry)
        report["stamp_to_present_lower_ms"]=summarize(since_return)
        report["scene_update_ms"]=summarize(presentation)
        report["mesh_build_ms_per_present"]=summarize(mesh)
        report["state_hash"]=state_digest()
