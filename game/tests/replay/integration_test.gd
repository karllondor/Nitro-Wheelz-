extends SceneTree
## Combined A86 / Task01 / Task02 / Task03 / Task04 contract, fresh test profile.
const Race = preload("res://scenes/race.tscn")
const Stage = preload("res://scripts/replay/replay_stage.gd")
const Store = preload("res://scripts/replay/replay_store.gd")
const Take = preload("res://scripts/replay/replay_take.gd")
const TimeOfDay = preload("res://scripts/lighting/time_of_day.gd")
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        push_error(message)

func _run() -> void:
    if DirAccess.dir_exists_absolute(Store.DIR):
        push_error("Replay integration test needs a fresh test profile.")
        quit(1)
        return
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/benchmark_oval.json")
    ProjectSettings.set_setting("nitro/car_variant","a86_kitsune")
    ProjectSettings.set_setting("nitro/selected_time_of_day",TimeOfDay.Preset.NIGHT)
    var race = Race.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    race.set_process(false)
    check(race.replay_recorder != null,"Solo scene creates recorder")
    check(race.car_root.has_popups(),"Combined replay uses real KITSUNE pop-ups")
    if race.replay_recorder == null:
        race.queue_free()
        quit(1)
        return
    race.race_environment.restore_atmosphere_state({"phase_seconds":9.0,"clouds":true},true)
    race.car_root.set_popups(0.5)
    race.replay_recorder.tick(race,0.0,0.0,0.0,{}, {})
    var waiting: Dictionary = race.replay_recorder.take.visual_state(0.0)
    check(is_equal_approx(waiting.phase_seconds,9.0) and is_equal_approx(waiting.popup_open,0.5),
        "Waiting before GAS refreshes the initial cloud and pop-up sample")
    _reverse_states(race)

    # Capture actual controller states into two frames with known wind phases.
    race.model.reset(race.track.start_position(),race.track.start_heading())
    race.time_elapsed = 0.0
    race._update_visuals()
    race.race_environment.restore_atmosphere_state({"phase_seconds":12.0,"clouds":true},true)
    race.car_root.set_popups(0.25)
    race.replay_recorder.begin(race)
    race.race_environment.restore_atmosphere_state({"phase_seconds":14.0,"clouds":false},true)
    race.car_root.set_popups(1.0)
    race.replay_recorder._frame(race,1.0,0.0,0.0,0.0,race.last_progress,0.0)
    var take: Take = race.replay_recorder.take
    check(take.validate(),"Captured visual stream validates")
    var middle := take.visual_state(0.5)
    check(is_equal_approx(middle.phase_seconds,13.0) and is_equal_approx(middle.popup_open,0.625),
        "Cloud phase and pop-up pose interpolate from captured samples")
    take.visuals[Take.POPUP] = 2.0
    check(not take.validate(),"Reject out-of-range pop-up data")
    take.visuals[Take.POPUP] = 0.25
    take.visuals[Take.VISUAL_WIDTH+Take.VT] = 0.75
    check(not take.validate(),"Reject visual timestamps that do not match poses")
    take.visuals[Take.VISUAL_WIDTH+Take.VT] = 1.0
    var original_edges := take.smoke_edges
    take.smoke_edges = PackedFloat32Array([0,1.0/120,0.425,1.0])
    check(Store.save(take,true)==Store.LAST,"Write optional 120 Hz smoke metadata")
    var bytes := FileAccess.get_file_as_bytes(Store.DIR.path_join(Store.LAST))
    check(bytes.decode_u32(4) == 2,"Summer files keep the QA and Winter v2 envelope")
    var disk := Store.read(Store.LAST)
    check(disk != null and disk.frames == take.frames and disk.visuals == take.visuals and disk.smoke_edges == take.smoke_edges,
        "Exact pose, visuals and smoke transition round trip")
    take.smoke_edges = PackedFloat32Array([0.5,0.25])
    check(not take.validate(),"Reject out-of-order smoke transitions")
    take.smoke_edges = PackedFloat32Array([take.duration()+1])
    check(not take.validate(),"Reject smoke beyond the saved line")
    take.smoke_edges = original_edges
    take.rear_spin = PackedFloat32Array([0,-8])
    take.meta.conditions = {"revision":1,"season":"WINTER","surface":"COMPACTED_SNOW","weather":"SNOWFALL"}
    var legacy_winter := Store.save(take)
    check(not legacy_winter.is_empty() and Store.read(legacy_winter).rear_angle(0.5,0.0) == -4.0,
        "Winter v3 keeps the separate recorded rear-axle rotation")
    take.meta.conditions = {"revision":2,"season":"WINTER","surface":"FRESH_SNOW","weather":"SNOWFALL"}
    take.dynamic_snow = true
    var winter := Store.save(take)
    var copy := Store.read(winter)
    check(copy != null and copy.dynamic_snow and copy.rear_spin == take.rear_spin
        and copy.snow_events == take.snow_events, "Winter v4 preserves the snow channel")
    take.snow_events = PackedByteArray([1])
    check(not take.validate(),"Truncated Winter contact block rejected")
    take.snow_events.clear()
    take.dynamic_snow = false
    take.rear_spin.clear()
    take.meta.erase("conditions")
    _legacy_file(take,2)
    var v2 := Store.read("take-2.nwr")
    check(v2 and v2.visuals == take.visuals and v2.smoke_edges.is_empty(),"Version-2 saved visual stream remains readable")
    _legacy_file(take,1)
    var legacy := Store.read("take-109117118.nwr")
    check(legacy != null and legacy.visuals.is_empty() and legacy.frames == take.frames,
        "Existing version-1 recordings remain readable")
    check(not Store.summary("take-109117118.nwr").is_empty(),"Library can list version-1 recordings")
    check(legacy != null and legacy.format_version == 1 and disk != null and disk.format_version == 2,
        "Diagnostics preserve actual v1 and v2 wire versions")
    if disk == null:
        race.queue_free()
        quit(1)
        return

    var previous_hash: String = disk.meta.car_sha256
    disk.meta.car_sha256 = "a".repeat(64)
    check(Stage.availability(disk).is_empty() and not Stage.recorded_model_matches(disk),
        "Changed catalog asset permits viewing the saved line with disclosure")
    disk.meta.car_sha256 = previous_hash
    var stage := Stage.new()
    root.add_child(stage)
    stage.setup(disk)
    stage.display(0.5,true)
    check(is_equal_approx(stage.environment.atmosphere_state().phase_seconds,13.0),
        "Library stage restores captured cloud phase")
    check(is_equal_approx(stage.car.popup_open,0.625) and not stage.lamps.spots[0].visible,
        "Seek restores partial pop-up geometry before enabling beams")
    await create_timer(0.08).timeout
    check(is_equal_approx(stage.environment.atmosphere_state().phase_seconds,13.0),
        "Paused standalone replay does not advance atmosphere wall clock")
    stage.display(1.0,true)
    check(is_equal_approx(stage.car.popup_open,1.0) and stage.lamps.spots[0].visible,
        "Open recorded pop-ups enable headlights")
    check(not stage.environment.atmosphere_state().clouds,"Recorded cloud visibility is restored")
    stage.display(0.25,true)
    check(is_equal_approx(stage.environment.atmosphere_state().phase_seconds,12.5)
        and stage.environment.atmosphere_state().clouds,"Backward seek restores wind and cloud visibility")
    stage.queue_free()
    await process_frame
    await process_frame

    # Real Results -> WATCH REPLAY -> same Results, without replaying persistence.
    race.race_environment.restore_atmosphere_state({"phase_seconds":77.0,"clouds":false})
    race.finished = true
    race.time_elapsed = take.duration()
    race.replay_recorder.completed = true
    race._show_results()
    var board = race.results_layer.get_child(0)
    var watch := board.get_node_or_null("WATCH REPLAY") as Button
    var retry := board.get_node_or_null("RESTART") as Button
    check(watch != null and retry != null and watch != retry,"Results provides independent watch and restart actions")
    if watch != null:
        watch.pressed.emit()
        await create_timer(0.3).timeout
        var studio = race.get_node_or_null("ReplayStudio")
        check(studio != null and studio.state == studio.PAUSED,"Actual watch callback opens paused studio")
        if studio != null:
            await _check_studio_corner(race, studio)
            studio.seek(0.5)
            check(is_equal_approx(studio.stage.environment.atmosphere_state().phase_seconds,13.0),
                "Borrowed race environment follows replay seek")
            studio.play()
            await create_timer(0.33).timeout
            check(studio.seconds > 0.5 and studio.stage.environment.atmosphere_state().phase_seconds > 13.0,
                "Borrowed environment advances with replay while host race is disabled")
            studio._close()
            await process_frame
            check(is_equal_approx(race.race_environment.atmosphere_state().phase_seconds,77.0)
                and not race.race_environment.atmosphere_state().clouds,
                "Leaving replay restores borrowed atmosphere without changing preferences")
            check(race.results_layer.get_child(0)==board and race.results_layer.visible,
                "Returning retains the same results instance")
    if retry != null:
        retry.pressed.emit()
        check(not race.finished and race.replay_recorder.take.count()==1,"Restart remains a fresh live run")
    race.queue_free()
    await process_frame
    await process_frame
    if failures == 0:
        print("PASS: combined replay results, resolved reverse, A86 pop-ups, captured wind, pause/seek/return and NWR v1/v2/v3/v4")
    quit(1 if failures else 0)

func _check_studio_corner(race, studio) -> void:
    var point: Vector2 = race.quick_panel.corner.get_center()
    var expected_car: String = ""
    if studio.has_method("cycle_car"):
        var cars: Array = studio.stage.Cars.ORDER
        expected_car = cars[(cars.find(studio.stage.variant) + 1) % cars.size()]
    var finger := InputEventScreenTouch.new()
    finger.index = 5
    finger.position = point
    finger.pressed = true
    root.push_input(finger, true)
    await create_timer(0.85).timeout
    check(not race.quick_panel.is_processing() and race.quick_panel.sheet == null,
            "Held Studio corner has no race input owner")
    finger.pressed = false
    root.push_input(finger, true)
    check(studio.state == studio.PAUSED, "CAR SWAP corner leaves transport paused")
    if not expected_car.is_empty():
        check(studio.stage.variant == expected_car, "One release advances one replay car")

func _reverse_states(race) -> void:
    race.race_started = true
    race.model.velocity = -race.model.forward()
    _step(race)
    check(not race.lamps.get_replay_state().reverse,"Passive rollback leaves local reverse lamps off")
    check(not (int(race.replay_recorder.take.sample(race.time_elapsed)[Take.FLAGS]) & Take.REVERSE),
        "Recorder uses resolved lamps instead of backward velocity")
    Input.action_press("brake")
    _step(race)
    check(race.lamps.get_replay_state().reverse and (race.lamps.bits & race.LAMPS.BRAKING) != 0,
        "Powered reverse and STOP can both be active")
    check((int(race.replay_recorder.take.sample(race.time_elapsed)[Take.FLAGS]) & Take.REVERSE) != 0,
        "Recorder retains resolved reverse")
    Input.action_release("brake")
    _step(race)
    check(race.lamps.get_replay_state().reverse,"Reverse selection remains on while coasting backward")
    Input.action_press("throttle")
    _step(race)
    check(not race.lamps.get_replay_state().reverse,"Forward intent clears reverse before velocity changes sign")
    Input.action_release("throttle")
    race.model.reset(race.track.start_position(),race.track.start_heading())
    race._update_visuals()
    check(not race.lamps.get_replay_state().reverse,"Reset clears selected reverse")

func _step(race) -> void:
    for i in 6:
        race._physics_process(1.0/120.0)

func _legacy_file(take: Take, version: int) -> void:
    var meta := take.meta.duplicate(true)
    meta.erase("atmosphere")
    var payload := PackedByteArray()
    var blocks := [JSON.stringify(meta).to_utf8_buffer(),take.frames.to_byte_array(),
            take.impacts.to_byte_array(),take.marks.to_byte_array()]
    if version == 2:
        blocks.append(take.visuals.to_byte_array())
    for block in blocks:
        var offset := payload.size()
        payload.resize(offset+4)
        payload.encode_u32(offset,block.size())
        payload.append_array(block)
    var out := FileAccess.open(Store.DIR.path_join("take-109117118.nwr" if version == 1 else "take-2.nwr"),FileAccess.WRITE)
    out.store_buffer(Store.MAGIC.to_ascii_buffer())
    out.store_32(version)
    out.store_buffer(Store._digest(payload))
    out.store_buffer(payload)
    out.close()
