extends SceneTree
## SPATIAL AUDIO 3.0 (issue #135, OPUS HYBRID branch). Real race scene, real panel controls, real refill path.
##   godot --headless --path game --script res://tests/spatial_audio_test.gd
## Checks, for KAIJU, KITSUNE, RYU-32, E30 and LADA 13B:
##  * a LEGACY race keeps the single original player (no spatial nodes until SPATIAL is chosen);
##  * SPATIAL 3D from the panel: six emitters at the car's own positions (sockets / car data), one listener on the
##    current camera, the synth is never restarted (same voice instance, blocks keep coming);
##  * separated layers for STOCK, NITRO HYBRID, OPUS 2.0 and OPUS HYBRID: finite, engine + exhaust carry signal,
##    tyres silent without slip and alive with slip, collision after an impact;
##  * ASTRA 2.0, OPUS 2.1 and ASTRA 2.1 have no separated layers: honest fallback to LEGACY, and back;
##  * camera cuts (top-down / chase / chase close), pause / resume, LEGACY <-> SPATIAL, mixer, leaving the race;
##  * render cost with layers on vs off.
const Race = preload("res://scenes/race.tscn")
const C = preload("res://scripts/audio/engine_comparison.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const Spatial = preload("res://scripts/audio/spatial_audio.gd")
const Voice = preload("res://scripts/audio/engine_voice.gd")
const AUDIO = preload("res://scripts/audio/drive_audio.gd")

const TEST_CARS := {"a86_kaiju":"a86_kaiju", "a86_kitsune":"a86_kitsune", "blue":"ryu32_v8", "e30":"e30_blessed", "red":"lada_13b"}
const SEPARATED := ["STOCK", "HYBRID", "OPUS", "OPUS_HYBRID"]
const LEGACY_ONLY := ["ASTRA", "OPUS21", "ASTRA21"]
const N := 368
var failures := 0
var lines: PackedStringArray = []

func _initialize() -> void:
    call_deferred("_run")

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", message)

## Wait until cond() holds (a crossfade's old path stops once it has played out), at most ms.
func _until(cond: Callable, ms: int) -> void:
    var t0 := Time.get_ticks_msec()
    while not cond.call() and Time.get_ticks_msec() - t0 < ms:
        await process_frame

func _wait_ms(ms: int) -> void:
    var t0 := Time.get_ticks_msec()
    while Time.get_ticks_msec() - t0 < ms:
        await process_frame

## RMS per stem of one interleaved block (-1 when a value is not finite).
static func _stem_rms(stems: PackedFloat32Array, frames: int) -> PackedFloat32Array:
    var acc := PackedFloat32Array([0, 0, 0, 0, 0])
    if stems.size() != frames * Voice.STEM_COUNT:
        return PackedFloat32Array([-1, -1, -1, -1, -1])
    for i in frames:
        for l in Voice.STEM_COUNT:
            var v: float = stems[i * Voice.STEM_COUNT + l]
            if not is_finite(v):
                return PackedFloat32Array([-1, -1, -1, -1, -1])
            acc[l] += v * v
    for l in Voice.STEM_COUNT:
        acc[l] = sqrt(acc[l] / frames)
    return acc

func _block(a: C, frames: int) -> PackedFloat32Array:
    a.render(frames)
    return _stem_rms(a.last_stems, frames)

func _run() -> void:
    Spatial.reset_mix()
    AUDIO.preferred_output = AUDIO.Output.LEGACY
    var buses0 := AudioServer.bus_count
    var orphans0 := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
    var first := true
    for variant: String in TEST_CARS:
        await _car(variant, TEST_CARS[variant], first)
        first = false
    check(AudioServer.bus_count == buses0 + 1, "one car-audio bus for the whole session (%d -> %d)" % [buses0, AudioServer.bus_count])
    await _mixer()
    await _cost()
    for i in 4:
        await process_frame
    var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
    check(orphans <= orphans0, "no orphan nodes left (%d -> %d)" % [orphans0, orphans])
    AUDIO.preferred_output = AUDIO.Output.LEGACY
    Spatial.reset_mix()
    for l in lines:
        print(l)
    if failures == 0:
        print("PASS: spatial audio 3.0 - LEGACY race unchanged (one player), six emitters per car at its own positions, ",
            "camera listener (top-down / chase / close) without synth restarts, separated layers for STOCK / NITRO HYBRID / ",
            "OPUS 2.0 / OPUS HYBRID, honest LEGACY fallback for ASTRA 2.0 / OPUS 2.1 / ASTRA 2.1, pause, mixer, no leaks")
    quit(1 if failures > 0 else 0)

func _car(variant: String, key: String, use_buttons: bool) -> void:
    CARS.select(variant)
    var race = Race.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    for i in 3:
        await process_frame
    await _wait_ms(150)
    var sfx: NitroDriveAudio = race.sfx
    var a: C = sfx.comparison
    check(a.car_key == key, "%s: profile key %s" % [variant, a.car_key])
    if not sfx.is_active():
        sfx.activate()
    # LEGACY (default): exactly the original single player, no spatial node.
    var players0 := 0
    for c in sfx.get_children():
        if c is AudioStreamPlayer or c is AudioStreamPlayer3D or c is Node3D:
            players0 += 1
    check(sfx.spatial == null and players0 == 1 and sfx.output == AUDIO.Output.LEGACY,
        "%s: a LEGACY race has only the original player" % key)

    # SPATIAL 3D from the Developer Quick Panel.
    var p = race.quick_panel
    p.open()
    p._page("AUDIO")
    await process_frame
    if use_buttons:
        var pressed := false
        for b in p.sheet.find_children("*", "Button", true, false):
            if (b as Button).text == "SPATIAL 3D":
                (b as Button).pressed.emit()
                pressed = true
        check(pressed, "panel shows SPATIAL 3D")
    else:
        p._set_output(AUDIO.Output.SPATIAL)
    var voice0 = a._voice
    var blocks0 := sfx.perf.synth_blocks
    await _until(func(): return sfx.output == AUDIO.Output.SPATIAL and sfx._xf == sfx.Xfade.NONE, 1500)
    var sp: Spatial = sfx.spatial
    check(sfx.output == AUDIO.Output.SPATIAL and sp != null and sp.running, "%s: SPATIAL 3D on" % key)
    if sp == null:
        race.queue_free()
        await process_frame
        return
    check(sp.players.size() == 6 and sp.playbacks.size() == 6, "%s: six emitters" % key)
    var playing := 0
    for pl in sp.players:
        playing += int(pl.playing)
    check(playing == 6 and not sfx.synth_player.playing, "%s: emitters play, the stereo player is stopped after the fade" % key)
    check(a._voice == voice0 and sfx.perf.synth_blocks > blocks0, "%s: synth not restarted by the switch" % key)
    check(sp.listener.is_current(), "%s: the camera listener is current" % key)
    # Positions: the car's own data (engine ahead, exhaust behind, front / rear axle).
    var l: Array[Vector3] = sp.local
    check(sp.source.begins_with("CAR DATA"), "%s: emitters from car data (%s)" % [key, sp.source])
    check(l[Spatial.Emitter.ENGINE].z < -0.5 and l[Spatial.Emitter.EXHAUST].z > 1.6 and l[Spatial.Emitter.INTAKE].z < -0.5,
        "%s: engine and intake in front, exhaust at the rear (%s / %s)" % [key, l[0], l[1]])
    check(l[Spatial.Emitter.TYRES_FRONT].z < -0.9 and l[Spatial.Emitter.TYRES_REAR].z > 0.9, "%s: tyre emitters on the axles" % key)
    if key.begins_with("a86"):
        check(sp.source.contains("SOCKET Exhaust_L"), "%s: exhaust from the model socket (%s)" % [key, sp.source])
    var ex_world: Vector3 = sp.players[Spatial.Emitter.EXHAUST].global_position
    var en_world: Vector3 = sp.players[Spatial.Emitter.ENGINE].global_position
    var fwd: Vector3 = -race.car_root.global_transform.basis.z.normalized()
    check((en_world - ex_world).dot(fwd) > 2.5, "%s: the engine emitter is ahead of the exhaust in the world (%.2f m)" % [key, (en_world - ex_world).dot(fwd)])
    # Collision emitter: drift_track's normal points from the car towards the wall it touches.
    var rgt: Vector3 = race.car_root.global_transform.basis.x.normalized()
    sp.set_contact(rgt)
    check(sp._contact.x > 0.8 and absf(sp._contact.z) < 0.5, "%s: wall on the right -> right side of the body (%s)" % [key, sp._contact])
    sp.set_contact(-fwd)
    check(sp._contact.z > 1.9, "%s: wall behind -> rear of the body (%s)" % [key, sp._contact])
    sp.set_contact(Vector3.ZERO)
    check(sp._contact.is_equal_approx(Vector3(0, 0.5, 0)), "%s: no contact -> centre" % key)
    lines.append("%s  source=%s  engine=%s  exhaust=%s  tyres F/R z=%.2f/%.2f" % [key, sp.source,
        l[0], l[1], l[3].z, l[4].z])

    # Separated layers per voice; voices without layers fall back to LEGACY.
    for id: String in C.VOICES:
        a.select(id)
        a.render(C.RAMP * 2)
        await _wait_ms(250)     # a switch back to SPATIAL arms first (3D playback starts at a physics tick)
        if id in LEGACY_ONLY:
            check(sfx.output == AUDIO.Output.LEGACY and sfx.synth_player.playing and sfx.output_label().contains("no separated layers"),
                "%s %s: honest fallback to LEGACY" % [key, id])
            continue
        check(sfx.output == AUDIO.Output.SPATIAL, "%s %s: plays SPATIAL" % [key, id])
        # The race's own audio inputs (drive_tick / wall_event): the QA synth drives every voice in ACOUSTIC.
        for i in 40:
            sfx.drive_tick(90.0, 0.0, 0.85, 0.0, false, 1.0 / 60.0)
        var r := _block(a, N)
        check(r[0] >= 0.0, "%s %s: finite layers" % [key, id])
        # The 13B rotary has no valvetrain: STOCK keeps a faint bed, the other voices none by design. Its front
        # (bonnet side) is then the ITB intake.
        var front_ok: bool = r[Voice.Stem.ENGINE] > 1e-4 or (key == "lada_13b" and id != "STOCK" and r[Voice.Stem.INTAKE] > 1e-3)
        check(front_ok and r[Voice.Stem.EXHAUST] > 1e-3 and r[Voice.Stem.INTAKE] > 1e-3,
            "%s %s: engine / intake / exhaust layers carry signal %s" % [key, id, r])
        check((a.last_stem_active & (1 << Voice.Stem.TYRES)) == 0 and r[Voice.Stem.TYRES] < 1e-6, "%s %s: tyres silent without slip" % [key, id])
        for i in 40:
            sfx.drive_tick(90.0, 32.0, 0.85, 0.0, false, 1.0 / 60.0)
        var rs := _block(a, N)
        rs = _block(a, N)
        check((a.last_stem_active & (1 << Voice.Stem.TYRES)) != 0 and rs[Voice.Stem.TYRES] > 1e-4, "%s %s: tyres with slip %s" % [key, id, rs])
        sfx.wall_event(14.0)
        var ri := _block(a, N)
        check((a.last_stem_active & (1 << Voice.Stem.COLLISION)) != 0 and ri[Voice.Stem.COLLISION] > 1e-4, "%s %s: collision layer after an impact %s" % [key, id, ri])
        for i in 40:
            sfx.drive_tick(0.0, 0.0, 0.0, 0.0, false, 1.0 / 60.0)
        if variant == "a86_kaiju":
            lines.append("  %-11s rms ENG %.4f EXH %.4f INT %.4f | slip TYR %.4f | impact COL %.4f" % [id,
                r[0], r[1], r[2], rs[3], ri[4]])
    a.select("STOCK")
    a.render(C.RAMP * 2)
    await _wait_ms(200)
    check(sfx.output == AUDIO.Output.SPATIAL and sp.running, "%s: back to SPATIAL with STOCK" % key)

    # Camera cuts: the listener follows, no synth restart, no pitch jump.
    var voice1 = a._voice
    for mode in [1, 2, 0, 1]:
        race.set_camera_mode(mode, false)
        var blocks1 := sfx.perf.synth_blocks
        await _wait_ms(250)
        var cam: Camera3D = race.get_viewport().get_camera_3d()
        if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
            check(sp.listener_mode.begins_with("TOP-DOWN") and sp.listener.global_position.distance_to(race.car_root.global_position) < 60.0,
                "%s: top-down listener above the view (%s)" % [key, sp.listener.global_position])
        else:
            check(sp.listener.global_position.distance_to(cam.global_position) < 0.01, "%s: listener on the chase camera" % key)
        check(a._voice == voice1, "%s: camera %d keeps the same voice" % [key, mode])
        check(sfx.perf.synth_blocks > blocks1, "%s: camera %d synthesis continues (%d -> %d)" % [key, mode, blocks1, sfx.perf.synth_blocks])
        check(absf(sp.pitch - 1.0) < 1e-6, "%s: camera %d no pitch change without Doppler (%.4f)" % [key, mode, sp.pitch])

    # Pause / resume.
    sfx.pause_audio(true)
    var paused := 0
    for pl in sp.players:
        paused += int(pl.stream_paused)
    check(paused == 6, "%s: pause holds every emitter" % key)
    sfx.pause_audio(false)
    await _wait_ms(80)
    for pl in sp.players:
        check(not pl.stream_paused, "%s: resume" % key)

    # Back to LEGACY: the original player again, emitters fade out and stop.
    p._set_output(AUDIO.Output.LEGACY)
    await _until(func(): return sfx._xf == sfx.Xfade.NONE, 1500)
    playing = 0
    for pl in sp.players:
        playing += int(pl.playing)
    check(sfx.output == AUDIO.Output.LEGACY and sfx.synth_player.playing and playing == 0 and not sp.listener.is_current(),
        "%s: LEGACY MIX restores the original player (output %d, stereo %s, emitters playing %d, listener %s, xf %d)" % [key,
        sfx.output, sfx.synth_player.playing, playing, sp.listener.is_current(), sfx._xf])
    # Leave the race: the spatial node goes with it.
    p._set_output(AUDIO.Output.SPATIAL)
    await _wait_ms(80)
    var sp_ref: WeakRef = weakref(sp)
    race.queue_free()
    for i in 3:
        await process_frame
    check(sp_ref.get_ref() == null, "%s: leaving the race frees the emitters" % key)
    AUDIO.preferred_output = AUDIO.Output.LEGACY

func _mixer() -> void:
    Spatial.reset_mix()
    Spatial.mix_db[Voice.Stem.EXHAUST] = -40.0
    check(is_equal_approx(Spatial.layer_db(Voice.Stem.EXHAUST), Spatial.MIX_MIN_DB), "fader floor -24 dB")
    Spatial.mix_db[Voice.Stem.EXHAUST] = 12.0
    check(is_equal_approx(Spatial.layer_db(Voice.Stem.EXHAUST), Spatial.MIX_MAX_DB), "fader ceiling +6 dB")
    Spatial.soloed[Voice.Stem.TYRES] = true
    check(Spatial.layer_db(Voice.Stem.ENGINE) <= Spatial.SILENT_DB and Spatial.layer_db(Voice.Stem.TYRES) == 0.0, "SOLO")
    Spatial.muted[Voice.Stem.TYRES] = true
    check(Spatial.layer_db(Voice.Stem.TYRES) <= Spatial.SILENT_DB, "MUTE wins")
    Spatial.reset_mix()
    for i in 5:
        check(Spatial.layer_db(i) == 0.0, "RESET MIX")

## Same voice, same operating point: render cost with separated layers vs the legacy stereo block.
func _cost() -> void:
    CARS.select("a86_kaiju")
    var race = Race.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    for i in 3:
        await process_frame
    var a: C = race.sfx.comparison
    race.sfx.deactivate()
    for id: String in SEPARATED:
        a.select(id)
        a.render(C.RAMP * 2)
        var us := []
        for on in [false, true, false, true]:
            a.set_stem_mode(on)
            for i in 20:
                a.tick(80.0, 0.7, 0.2, 1.0 / 60.0)
                a.render(N)
            var t0 := Time.get_ticks_usec()
            for i in 60:
                a.tick(80.0, 0.7, 0.2, 1.0 / 60.0)
                a.render(N)
            us.append(float(Time.get_ticks_usec() - t0) / 60.0)
        var off: float = minf(us[0], us[2])
        var on_: float = minf(us[1], us[3])
        var block_ms := 1000.0 * N / 22050.0
        lines.append("cost %-11s legacy %.0f us  layers %.0f us  per %.1f ms block (x%.2f, %.0f%% of real time)" % [
            id, off, on_, block_ms, on_ / maxf(off, 1.0), 100.0 * on_ / (block_ms * 1000.0)])
        check(on_ < off * 1.6 + 150.0, "%s: separated layers cost at most ~1.6x the legacy block" % id)
    a.set_stem_mode(false)
    race.queue_free()
    for i in 3:
        await process_frame
