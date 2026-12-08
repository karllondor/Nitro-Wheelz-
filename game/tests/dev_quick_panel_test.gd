extends SceneTree
## Normal race/UI entry points, real DSP output, bounded lifetimes. Run using a
## fresh XDG_DATA_HOME. OUT_DIR optionally preserves original PCM and stills.
const Race = preload("res://scenes/race.tscn")
const C = preload("res://scripts/audio/engine_comparison.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
var failures := 0
var out := ""

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", message)

func _touch(index: int, pos: Vector2, down: bool, canceled := false) -> void:
    var event := InputEventScreenTouch.new()
    event.index = index
    event.position = pos
    event.pressed = down
    event.canceled = canceled
    root.push_input(event, true)

func _drag(index: int, pos: Vector2) -> void:
    var event := InputEventScreenDrag.new()
    event.index = index
    event.position = pos
    root.push_input(event, true)

func _button(panel, id: String) -> Button:
    return panel.sheet.find_child(id, true, false)

func _press(panel, id: String) -> void:
    var b := _button(panel, id)
    check(b != null and not b.disabled, "Available action " + id)
    if b != null and not b.disabled:
        b.pressed.emit()

func _witness(race) -> Array:
    return [race.model.position, race.model.heading, race.model.velocity, race.time_elapsed,
        race.scorer.total, race.lap_splits.duplicate(), race.sfx.synth.rpm, race.sfx.synth.load,
        race.sfx.synth._prev_gas, race.sfx.synth.gear, race.sfx.synth.boost]

func _shot(name: String) -> void:
    if out.is_empty() or DisplayServer.get_name() == "headless":
        return
    for i in 3:
        await process_frame
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    check(image != null and image.save_png(out.path_join(name + ".png")) == OK, "Portrait capture")

func _pcm(samples: PackedVector2Array) -> PackedByteArray:
    var bytes := PackedByteArray()
    bytes.resize(samples.size() * 4)
    for i in samples.size():
        bytes.encode_s16(4*i, roundi(clampf(samples[i].x, -1, 1) * 32767))
        bytes.encode_s16(4*i+2, roundi(clampf(samples[i].y, -1, 1) * 32767))
    return bytes

func _save(id: String, bytes: PackedByteArray) -> void:
    if out.is_empty():
        return
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = C.RATE
    wav.stereo = true
    wav.data = bytes
    check(wav.save_to_wav(out.path_join(id + ".wav")) == OK, "Original WAV " + id)

func _audition(a: C, mode: C.Source, frames: int, chunk: int = 368) -> PackedByteArray:
    a.listen(mode)
    var release := ceili(a._gain * C.RAMP)
    if release > 0:
        a.render(release) # drain only the outgoing samples
    var samples := PackedVector2Array()
    while samples.size() < frames:
        var block := a.render(mini(chunk, frames - samples.size()))
        samples.append_array(block)
    return _pcm(samples)

func _audio(race) -> void:
    var sfx = race.sfx
    var a: C = sfx.comparison
    var baseline = _witness(race)
    a.select("STOCK")
    a.set_trim(-6)
    a.select("ASTRA")
    check(a.trim_db == 0.0, "Natural gain on independent voice")
    a.select("STOCK")
    check(a.trim_db == -6.0, "Manual level retained for each variant")
    a.set_trim(0)
    var player: WeakRef = weakref(sfx.synth_player)
    var playback: WeakRef = weakref(sfx.synth_playback)
    var peak := 0.0
    for id: String in ["ASTRA","OPUS","STOCK"]:
        if id == "STOCK":
            # The control witness saw an impact while the previous voice was
            # audible. Returning to STOCK must not replay the stale thump.
            sfx.wall_event(14.0)
        a.select(id)
        var block := a.render(C.RAMP * 2)
        if id == "STOCK":
            check(a._voice._imp_t >= 1.0 and sfx.synth._imp_t < 0.1, "No stale impact on live return")
        check(block[C.RAMP-1].length() < 0.00001 and block[C.RAMP].length() < 0.005, "Mute seam " + id)
        check(a.active_variant() == id and _witness(race) == baseline, "Preserve live race and raw throttle " + id)
        check(a._voice.gear == sfx.synth.gear and a._voice.rpm == sfx.synth.rpm and a._voice.load == sfx.synth.load, "Live voice operating point " + id)
        for sample in block:
            peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
    check(peak > 0.001 and peak <= 1.0, "Audible, bounded switch PCM")
    # Initialize the synthetic comparison capture at the same idle used by the
    # source recording. This is test setup, after the live continuity checks.
    sfx.reset()
    a.record(true)
    for tick in 300:
        var gas := 1.0 if tick >= 60 and tick < 240 else 0.0
        sfx.drive_tick(clampf((tick-60)*0.48,0,86), 0, gas, 0, false, 1.0/60)
    a.record(false)
    var history := a.trace.duplicate(true)
    check(history[0][C.Field.THROTTLE] == 0.0 and history[120][C.Field.THROTTLE] == 1.0 and history[200][C.Field.RPM] > history[0][C.Field.RPM]+100,
            "Recorded trace contains actual throttle and RPM change")
    var digests := {}
    for mode: C.Source in [C.Source.TRACE, C.Source.STARTUP]:
        digests.clear()
        var duration := C.RATE * (5 if mode == C.Source.TRACE else 2)
        for id: String in C.VOICES:
            check(C.available(id), "All comparison voices included")
            if not C.available(id):
                continue
            a.select(id)
            var bytes := _audition(a, mode, duration)
            _save(("trace-" if mode == C.Source.TRACE else "start-") + id.to_lower(), bytes)
            check(not digests.has(bytes.hex_encode().sha256_text()), "Distinct real DSP " + id)
            digests[bytes.hex_encode().sha256_text()] = true
            var again := _audition(a, mode, duration, 173)
            check(again == bytes, "Bit-identical repeat on frozen trace or ignition " + id)
            check(a.trace == history, "Audition keeps captured trace " + id)
    a.listen(C.Source.LIVE)
    a.render(C.RAMP * 2)
    a.record(true)
    for i in 1100:
        sfx.drive_tick(70, 10, 0.8, 0, false, 1.0/120)
    check(not a.recording and a.trace.size() == C.MAX_TICKS, "Bounded eight-second capture")
    sfx.pause_audio(true)
    a.select("OPUS")
    var paused_pos := a._position
    sfx._process(0.1)
    check(sfx.synth_player.stream_paused and paused_pos == a._position, "Pause freezes generator and audition clock")
    sfx.pause_audio(false)
    var old: WeakRef = weakref(a._voice)
    a.render(C.RAMP * 2)
    check(old.get_ref() == null, "Retired independent voice released")
    # Warm all scripts and materialize transient callbacks before sampling.
    var refs := int(Performance.get_monitor(Performance.OBJECT_COUNT))
    var mem := OS.get_static_memory_usage()
    for i in 120:
        a.select(C.VOICES[i % C.VOICES.size()])
        if i%4 == 0:
            a.render(43) # second request mid-ramp
        a.render(2 * C.RAMP)
    a.select("OPUS")
    a.render(2 * C.RAMP)
    var growth := OS.get_static_memory_usage() - mem
    var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT)) - refs
    print("Switch stress: ", growth, " bytes; ", objects, " live object delta")
    check(growth < 1_000_000 and objects < 16, "Bounded switch memory and object count")
    check(player.get_ref() == sfx.synth_player and playback.get_ref() == sfx.synth_playback and sfx.get_child_count() == 1, "Original single player and playback")
    check(a._voice.start_phase == a._voice.PH_RUN, "Live change never cranks")

func _hold_while_driving(race) -> void:
    var p = race.quick_panel
    var geo: Dictionary = race.touch._layout()
    var gas: Vector2 = Rect2(geo.gas).get_center()
    var stick: Vector2 = geo.joystick_center
    var corner: Vector2 = p.corner.position + Vector2(2, 2)
    _touch(4, gas, true)
    _touch(5, stick, true)
    _drag(5, stick + Vector2(geo.joystick_radius * 0.6, 0))
    var steer: float = race.touch.steer
    var start := Time.get_ticks_msec()
    _touch(2, corner, true)
    _touch(3, corner, false)
    while p.sheet == null and Time.get_ticks_msec() - start < 20000:
        await process_frame
    check(p.sheet != null and Time.get_ticks_msec()-start >= 790, "Third finger holds new left edge for 800 ms")
    _touch(2, corner, false)
    check(race.touch.throttle > 0 and steer > 0 and race.touch.steer == steer, "Gas and joystick keep independent contacts")
    _touch(5, stick, false)
    _touch(4, gas, false)
    check(race.touch.contacts.is_empty(), "Release clears all three contacts")

func _run() -> void:
    out = OS.get_environment("OUT_DIR")
    # Isolate engine audio from the unrelated always-playing Ogg autoload.
    var music = root.get_node("Music").player
    if music != null:
        music.stop()
        music.stream = null
    Style.profile_override = "mobile"
    preload("res://scripts/ui/touch_diagnostics.gd").set_enabled(true)
    NWTokens.simulated_insets = Vector4(8, 32, 12, 24)
    if not out.is_empty():
        preload("res://scripts/dev_settings.gd").set_value("developer", "shadow_quality", 6)
    ProjectSettings.set_setting("nitro/selected_track", "res://tracks/benchmark_oval.json")
    ProjectSettings.set_setting("nitro/car_variant", "a86_kaiju")
    change_scene_to_packed(Race)
    await scene_changed
    var race = current_scene
    race.set_physics_process(false)
    race.sfx.set_process(false)
    var p = race.quick_panel
    var box = root.get_node("BlackBox")
    if not box.active:
        p.open()
        _press(p, "BLACK BOX")
        for label: String in ["REPORT BUG", "MARK INCIDENT", "LIVE MONITOR"]:
            check(_button(p, label).disabled, "Recorder-off availability " + label)
        _press(p, "AUDIO")
        _press(p, "ASTRA")
        race.sfx.comparison.render(2*C.RAMP)
        check(race.sfx.comparison.active_variant() == "ASTRA", "Independent audio access with recorder off")
        unload_current_scene()
        await process_frame
        if failures == 0:
            print("PASS: disabled recorder keeps audio available and incident controls disabled")
        quit(int(failures > 0))
        return
    check(p != null, "Quick panel in race")
    if p == null:
        quit(1)
        return
    var corner: Vector2 = p.corner.position + Vector2(2, 2)
    var safe := Style.safe_play_rect(root)
    check(p.corner.size.is_equal_approx(safe.size * Vector2(0.27, 0.14)) and is_equal_approx(p.corner.end.x, safe.end.x) and is_equal_approx(p.corner.position.y, safe.position.y), "Safe-area corner extent and edge anchoring")
    var diag = race.get_node("Touch diagnostics")
    check(diag.who_takes(p.corner.position + Vector2(2,2)) == "DEV HOLD", "Diagnostic ownership at expanded edge")
    var geo: Dictionary = race.touch._layout()
    for action: String in ["camera", "pause"]:
        var area: Rect2 = geo[action]
        var overlap: Rect2 = area.intersection(p.corner)
        var pos := overlap.get_center() if overlap.has_area() else area.get_center()
        if overlap.has_area():
            check(diag.who_takes(pos) == action.to_upper(), "Diagnostic priority " + action)
        var camera_before: int = race.camera_mode
        _touch(7, pos, true)
        _touch(7, pos, false)
        check(not p.is_processing() and p.sheet == null, "Visible action owns press")
        if action == "camera":
            check(race.camera_mode != camera_before, "Camera receives the routed touch")
        else:
            check(race.paused, "Pause receives the routed touch")
            await process_frame
            race._toggle_pause()
            await process_frame
    await _shot("touch-diagnostics-owner-review")
    _touch(2, corner, true)
    _touch(2, corner, false)
    check(p.sheet == null and not p.is_processing(), "Short tap")
    _touch(2, corner, true)
    _drag(2, corner - Vector2(0, p.corner.size.y))
    _touch(2, corner, false)
    check(p.sheet == null and not p.is_processing(), "Drag cancels hold")
    _touch(2, corner, true)
    _touch(2, corner, false, true)
    check(not p.is_processing(), "System cancel")
    await _hold_while_driving(race)
    if p.sheet == null:
        quit(1)
        return
    check(p.sheet.size.x <= root.get_visible_rect().size.x + 1, "Panel fits viewport")
    _press(p, "OPUS")
    race.sfx.set_process(true)
    var until := Time.get_ticks_msec() + 20000
    while race.sfx.comparison.active_variant() != "OPUS" and Time.get_ticks_msec() < until:
        await process_frame
    check(race.sfx.comparison.active_variant() == "OPUS", "Panel selection reaches live generator refill")
    race.sfx.set_process(false)
    race.sfx.comparison.render(C.RAMP*2)
    check(box.game_context().state.engine_variant == "OPUS", "Black Box incident context")
    await _shot("panel-audio")
    _press(p, "GRAPHICS")
    var env = race.race_environment
    var old_bound: int = env._bound_option
    var quality: OptionButton = p.sheet.find_child("Render Quality",true,false)
    quality.item_selected.emit(0)
    check(env.shadow_quality() == 0 and env._bound_option == old_bound, "Quality queued for next load")
    await _shot("panel-graphics")
    _press(p, "RECOVERY")
    check(box.panel.page == "RECOVERY", "Existing Recovery tab")
    box.panel.cancel()
    await process_frame
    p.open()
    _press(p, "BLACK BOX")
    _press(p, "MARK INCIDENT")
    check(not box.reports.latest.is_empty(), "Immutable incident created")
    _press(p, "FULL DEVELOPER MODE")
    check(p.sheet.find_child("Developer categories",true,false) != null and current_scene == race, "Full Developer workspace in race")
    var developer = p.sheet.find_child("Developer categories", true, false).get_parent().get_parent()
    developer._set_touch_overlay(false)
    check(not race.has_node("Touch diagnostics"), "In-run diagnostic switch off")
    developer._set_touch_overlay(true)
    check(race.has_node("Touch diagnostics"), "In-run diagnostic switch on")
    p.cancel()
    _press(p, "LIVE MONITOR")
    check(box.panel.page == "LIVE MONITOR", "Existing monitor")
    box.panel.cancel()
    await process_frame
    p.open()
    _press(p, "BLACK BOX")
    _press(p, "REPORT BUG")
    for frame in 180:
        if box.panel != null and box.panel.page == "review":
            break
        await process_frame
    check(box.panel != null and box.panel.page == "review", "Existing REPORT BUG review")
    if box.panel:
        box.panel.cancel()
    await process_frame
    Input.action_press("throttle")
    for i in 150:
        race._physics_process(1.0/120)
    Input.action_release("throttle")
    check(race.race_started and race.time_elapsed > 0 and race.model.speed_kmh() > 0, "Actual moving car")
    _audio(race)
    p.open()
    race._toggle_pause()
    check(p.sheet == null and race.paused and race.sfx.synth_player.stream_paused, "Pause closes access")
    await process_frame
    race._toggle_pause()
    check(not race.paused and not race.sfx.synth_player.stream_paused, "Gameplay resume")
    race.finished = true
    p.open()
    check(p.sheet == null, "Results host cannot intercept the Replay Studio corner")
    var ref: WeakRef = weakref(race.sfx.comparison)
    unload_current_scene()
    # Let the asynchronous mixer release its playback before sampling teardown.
    var drain_until := Time.get_ticks_msec() + 350
    while Time.get_ticks_msec() < drain_until:
        await process_frame
    check(ref.get_ref() == null, "Race teardown releases comparison and capture")
    ProjectSettings.set_setting("nitro/selected_track", "res://tracks/nitro_wheelz_park.json")
    ProjectSettings.set_setting("nitro/park_mode", "free")
    change_scene_to_packed(Race)
    await scene_changed
    var park_race = current_scene
    check(park_race.park != null and not park_race.park.freezes(), "Drift Park Free Drive")
    await _hold_while_driving(park_race)
    if park_race.quick_panel.sheet:
        _press(park_race.quick_panel, "ASTRA")
        park_race.sfx.comparison.render(2*C.RAMP)
        check(park_race.sfx.comparison.active_variant() == "ASTRA", "Park live selection")
    unload_current_scene()
    await create_timer(0.4).timeout
    if failures == 0:
        print("PASS: quick panel touch, routing, graphics, Black Box, recorded and startup DSP, switching, pause, memory and gameplay")
    quit(1 if failures else 0)
