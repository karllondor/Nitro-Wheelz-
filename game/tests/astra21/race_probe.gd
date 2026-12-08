extends SceneTree
const LabRace = preload("res://scripts/audio/variants/astra21/race.tscn")
const Host = preload("res://scripts/audio/variants/astra21/comparison.gd")
var errors := PackedStringArray()
var result := {}
func check(ok: bool, label: String) -> void:
    if not ok:
        errors.append(label)
func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var args := OS.get_cmdline_user_args()
    var key := args[1] if args.size() > 1 else "a86_kaiju"
    var test_fill := int(args[2]) if args.size() > 2 else 4095
    ProjectSettings.set_setting("nitro/car_variant",key)
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/benchmark_oval.json")
    change_scene_to_packed(LabRace)
    await scene_changed
    var race = current_scene
    var host = race.sfx.comparison
    var player = race.sfx.synth_player
    var playback = race.sfx.synth_playback
    # Change the target only in this probe; preserve the real adaptive refill.
    race.sfx.base_fill = test_fill
    race.sfx.target_fill = test_fill
    for i in 40:
        await process_frame
    check(host._playing == Host.ID,"live ASTRA selected")
    check(host._voice.start_phase == 0,"engine initially OFF")
    host.record(true)
    Input.action_press("throttle",1)
    var phases := {}
    var time_ms := PackedFloat64Array()
    var fill_ms := PackedFloat64Array()
    var start := Time.get_ticks_usec()
    var skip_start: int = playback.get_skips()
    var occupancy_edge: float = (race.sfx.ring_frames-playback.get_frames_available())*1000.0/22050.0
    var before_blocks: int = race.sfx.perf.synth_blocks
    var generated := -1.0
    for i in 360:
        await process_frame
        var v = host._voice
        var elapsed := (Time.get_ticks_usec()-start)/1000000.0
        phases[str(v.start_phase)] = maxf(phases.get(str(v.start_phase),0.0),v.rpm)
        if v.start_phase == 2:
            result.held_catch_pedal = v.motor.pedal
        if v.generation_wait_us >= 0 and generated < 0:
            generated = v.generation_wait_us/1000.0
        fill_ms.append((race.sfx.ring_frames-playback.get_frames_available())*1000.0/22050.0)
        if race.sfx.perf.synth_blocks > before_blocks:
            before_blocks = race.sfx.perf.synth_blocks
            time_ms.append(race.sfx.perf.synth_ms_last)
        if i == 120:
            Input.action_release("throttle")
        if i == 160:
            Input.action_press("throttle",0.85)
            Input.action_press("steer_right",0.8)
            Input.action_press("handbrake",0.9)
        if i == 195:
            Input.action_release("handbrake")
        if i == 245:
            Input.action_release("steer_right")
            Input.action_press("steer_left",0.75)
        if elapsed > 6.0:
            break
    Input.action_release("throttle")
    Input.action_release("handbrake")
    Input.action_release("steer_right")
    Input.action_release("steer_left")
    host.record(false)
    check(phases.has("1") and phases.has("2") and phases.has("3"),"CRANK CATCH RUN on held input")
    check(result.get("held_catch_pedal",0.0) > 0.99,"raw held gas reached CATCH in real race")
    check(not host.trace.is_empty() and host.trace[0].size() == 23,"extended real race trace")
    check(playback == race.sfx.synth_playback and player == race.sfx.synth_player,"single unchanged playback")
    result.real_trace = []
    for row in host.trace:
        result.real_trace.append(Array(row))
    time_ms.sort()
    fill_ms.sort()
    result.merge({"profile":key,"target_frames":test_fill,"edge_queue_ms":occupancy_edge,
        "control_to_first_render_ms":generated,"phases_peak_rpm":phases,
        "queue_p05_ms":fill_ms[int(fill_ms.size()*0.05)],"queue_p95_ms":fill_ms[int(fill_ms.size()*0.95)],
        "refill_last_block_p95_ms":time_ms[int(time_ms.size()*0.95)],"refill_last_block_p99_ms":time_ms[int(time_ms.size()*0.99)],
        "skips":playback.get_skips()-skip_start,"perf":race.sfx.perf.snapshot()})
    race.set_physics_process(false)
    race.sfx.set_process(false)
    host.listen(Host.Source.TRACE)
    host.render(Host.RAMP)
    host.render(256)
    check(host._voice.dynamics,"trace dynamics")
    host.set_comparison_mode(false)
    host.render(Host.RAMP*2+512)
    check(not host._voice.dynamics,"acoustic mode locks control")
    race.quick_panel.open()
    check(race.quick_panel.sheet != null,"existing panel opens")
    race.quick_panel.close()
    for i in 90:
        host.select(["STOCK","ASTRA","OPUS",Host.ID][i%4])
        host.render(Host.RAMP*2+1)
    host.select(Host.ID)
    host.set_comparison_mode(true)
    host.listen(Host.Source.LIVE)
    host.render(Host.RAMP*2+1)
    check(playback == race.sfx.synth_playback,"switch stress retains same playback")
    result.errors = Array(errors)
    FileAccess.open(args[0],FileAccess.WRITE).store_string(JSON.stringify(result))
    print("ASTRA21 race ", "PASS" if errors.is_empty() else errors)
    quit(0 if errors.is_empty() else 1)
