extends SceneTree
## v0.1.63 (Task 04) audio lifecycle + refill strategy + diagnostics:
##  * created CONFIGURED and silent: no synthesis, nothing queued, volume off;
##  * explicit activate(): idempotent, starts playback, prefills, fades in;
##  * legacy auto-gate: a host with terrain still pending keeps it silent, the
##    frame after the terrain is ready it starts (the unchanged race.gd path);
##  * auto_activate = false is honoured (the Lead Developer's hook);
##  * pause / resume / silence / restart / deactivate / re-activate / free;
##  * synthesis in whole 368-frame blocks, time-budgeted, adaptive target fill
##    (grows after an underrun, shrinks after a calm spell, never below legacy);
##  * perf counters + overlay lines exist and are filled;
##  * one tyre-slip rule shared by squeal and marks (read-only signal).
const AUDIO = preload("res://scripts/audio/drive_audio.gd")
const PERF = preload("res://scripts/audio/audio_perf.gd")
const OVERLAY = preload("res://scripts/ui/audio_debug_overlay.gd")

var failed: bool = false

func _initialize() -> void:
    call_deferred("_run")

func _fail(msg: String) -> void:
    if failed:
        return
    failed = true
    printerr("FAIL: "+msg)
    quit(1)

func _wait_ms(ms: int) -> void:
    var t0: int = Time.get_ticks_msec()
    while Time.get_ticks_msec()-t0 < ms:
        await process_frame

func _frames(n: int) -> void:
    for i in range(n):
        await process_frame

func _make(auto: bool) -> NitroDriveAudio:
    var a: NitroDriveAudio = AUDIO.new()
    a.auto_activate = auto
    root.add_child(a)
    return a

## Host with the two properties the legacy hook reads from race.gd.
func _host() -> Node:
    var host_script := GDScript.new()
    host_script.source_code = "extends Node\nvar track = null\n"
    host_script.reload()
    var track_script := GDScript.new()
    track_script.source_code = "extends RefCounted\nvar pending_terrain: Dictionary = {}\n"
    track_script.reload()
    var host := Node.new()
    host.set_script(host_script)
    host.set("track",RefCounted.new())
    (host.get("track") as RefCounted).set_script(track_script)
    return host

func _run() -> void:
    # 1) Created silent: nothing synthesised, nothing queued, volume off.
    var a: NitroDriveAudio = _make(false)
    await _frames(15)
    if a.state != NitroDriveAudio.State.CONFIGURED or a.is_active():
        _fail("A new audio node must be CONFIGURED, not active")
        return
    if a.perf.synth_blocks != 0 or a.synth_playback.get_frames_available() != a.ring_frames:
        _fail("A configured node must not synthesise or queue audio (blocks %d, queued %d)" % [
            a.perf.synth_blocks,a.ring_frames-a.synth_playback.get_frames_available()])
        return
    if a.synth_player.volume_db > NitroDriveAudio.SILENT_DB+0.5:
        _fail("A configured node must be silent (volume %.1f dB)" % a.synth_player.volume_db)
        return
    if a.get_child_count() != 1:
        _fail("Exactly one audio player is expected")
        return
    # Configuration while silent still reaches the engine voice.
    a.configure_engine({"cylinders":8,"layout":"V8 test"})
    if a.synth.cylinders != 8 or a.synth.layout != "V8 test":
        _fail("configure_engine() must configure the synth while silent")
        return
    a.drive_tick(80.0,0.0,1.0,0.0,false,1.0/60.0)
    if a.perf.synth_blocks != 0:
        _fail("Driving input before activation must not synthesise audio")
        return

    # 2) Explicit activation: idempotent, prefilled, fades in.
    var emitted: Array = [0]
    a.activated.connect(func(): emitted[0] += 1)
    a.drive_tick(0.0,0.0,0.0,0.0,false,1.0/60.0)
    if not a.activate() or a.activate():
        _fail("activate() must start once and be idempotent")
        return
    if not a.is_active() or emitted[0] != 1:
        _fail("activate() must set ACTIVE and emit `activated` once")
        return
    if a.ring_frames-a.synth_playback.get_frames_available() < NitroDriveAudio.BLOCK_FRAMES:
        _fail("The idle engine must be queued by the time activate() returns")
        return
    var start_db: float = a.synth_player.volume_db
    await _wait_ms(150)
    var mid_db: float = a.synth_player.volume_db
    await _wait_ms(700)
    if not (start_db <= NitroDriveAudio.SILENT_DB+0.5 and mid_db > start_db and absf(a.synth_player.volume_db-NitroDriveAudio.VOLUME_DB) < 0.2):
        _fail("The engine must fade in (%.1f -> %.1f -> %.1f dB)" % [start_db,mid_db,a.synth_player.volume_db])
        return
    # 3) Whole fixed blocks only (partial blocks only when the ring is nearly empty).
    var cost: Dictionary = a.perf.synth_cost()
    if a.perf.synth_blocks < 5 or float(cost["avg_block_frames"]) < NitroDriveAudio.BLOCK_FRAMES-8:
        _fail("Synthesis must run in %d-frame blocks (got %d blocks, avg %.0f frames)" % [
            NitroDriveAudio.BLOCK_FRAMES,a.perf.synth_blocks,float(cost["avg_block_frames"])])
        return
    var lines: PackedStringArray = a.debug_lines()
    var text: String = "\n".join(lines)
    for key in ["ENGINE","RPM","LIFECYCLE ACTIVE","SYNTH","RING","UNDERRUNS","FRAME","VERDICT"]:
        if not text.contains(key):
            _fail("Overlay lines must contain %s:\n%s" % [key,text])
            return
    var snap: Dictionary = a.perf.snapshot()
    for key in ["synth","frame","ring_frames","underruns","consume_ratio","driver_quantum_ms","diagnosis","output_latency_ms","web"]:
        if not snap.has(key):
            _fail("perf snapshot lacks "+key)
            return

    # 4) Pause freezes synthesis, resume continues, silence mutes, restart clears.
    var blocks0: int = a.perf.synth_blocks
    a.pause_audio(true)
    await _frames(10)
    if a.perf.synth_blocks != blocks0 or not a.synth_player.stream_paused:
        _fail("Paused audio must not synthesise and must pause the player")
        return
    a.pause_audio(false)
    await _wait_ms(120)
    if a.perf.synth_blocks <= blocks0 or a.synth_player.stream_paused:
        _fail("Resume must continue synthesis")
        return
    a.silence()
    var blocks1: int = a.perf.synth_blocks
    await _frames(10)
    if a.perf.synth_blocks != blocks1 or not a.synth_muted:
        _fail("Silenced (results screen) audio must stop synthesising")
        return
    a.drive_tick(30.0,0.0,1.0,0.0,false,1.0/60.0)   # driving again un-mutes (restart path)
    a.wall_event(10.0)
    a.reset()
    if a.synth.rpm != a.synth.idle_rpm or a.synth_muted or a.audio_paused or a.synth_player.stream_paused or a.tyre_slip != 0.0:
        _fail("Restart must return to a quiet idle")
        return

    # 5) Deactivate: silent and empty again; re-activation works.
    var deact: Array = [0]
    a.deactivated.connect(func(): deact[0] += 1)
    a.deactivate()
    await _frames(5)
    var blocks2: int = a.perf.synth_blocks
    await _frames(10)
    if a.is_active() or deact[0] != 1 or a.perf.synth_blocks != blocks2:
        _fail("deactivate() must stop the engine and not auto-restart it")
        return
    if a.synth_playback.get_frames_available() != a.ring_frames or a.synth_player.volume_db > NitroDriveAudio.SILENT_DB+0.5:
        _fail("deactivate() must drop what was queued and silence the player")
        return
    if not a.activate() or not a.is_active():
        _fail("A deactivated node must be able to start again")
        return
    # 6) Leaving the race frees everything.
    var player: AudioStreamPlayer = a.synth_player
    a.queue_free()
    await _frames(3)
    if is_instance_valid(a) or is_instance_valid(player):
        _fail("Freeing the audio node must free its player")
        return

    # 7) Legacy auto-gate: stays silent while the host has terrain pending.
    var host: Node = _host()
    root.add_child(host)
    (host.get("track") as RefCounted).set("pending_terrain",{"archetype":"x"})
    var b: NitroDriveAudio = AUDIO.new()
    host.add_child(b)
    await _wait_ms(250)
    if b.is_active() or b.perf.synth_blocks != 0:
        _fail("LOADING TRACK: audio must stay silent while the terrain is pending")
        return
    (host.get("track") as RefCounted).set("pending_terrain",{})
    await _wait_ms(250)
    if not b.is_active():
        _fail("The audio must start by itself once the terrain is ready")
        return
    host.queue_free()
    await _frames(3)
    # No host terrain at all (garage, tests): starts on the first frame.
    var c: NitroDriveAudio = _make(true)
    await _wait_ms(200)
    if not c.is_active():
        _fail("A node without a loading host must start by itself")
        return
    c.queue_free()
    await _frames(2)

    # 8) Refill strategy, deterministic (no real underrun needed).
    var d: NitroDriveAudio = _make(false)
    await _frames(2)
    d.activate()
    var real_ring: int = d.ring_frames
    var real_base: int = d.base_fill
    # (a) adaptive fill: grows x1.5 after an underrun, capped below the ring, shrinks after a calm spell,
    #     never below the pre-0.1.63 fill.
    d.ring_frames = 8191
    d.base_fill = 4095
    d.target_fill = 4095
    d.perf.underruns += 1
    d._adapt_target()
    if d.target_fill != 6142 or d.perf.growth_events != 1:
        _fail("An underrun must grow the target fill x1.5 (got %d)" % d.target_fill)
        return
    d.perf.underruns += 1
    d._adapt_target()
    d.perf.underruns += 1
    d._adapt_target()
    if d.target_fill != 8191-NitroDriveAudio.BLOCK_FRAMES:
        _fail("The target fill must stay below the ring (got %d)" % d.target_fill)
        return
    d._clean_since_us -= 31*1000000
    d._adapt_target()
    if d.target_fill >= 8191-NitroDriveAudio.BLOCK_FRAMES or d.target_fill < d.base_fill:
        _fail("The fill must shrink after a calm spell and not below legacy (got %d)" % d.target_fill)
        return
    for i in range(40):
        d._clean_since_us -= 31*1000000
        d._adapt_target()
    if d.target_fill != d.base_fill:
        _fail("The fill must settle back at the legacy fill (got %d)" % d.target_fill)
        return
    d.ring_frames = real_ring
    d.base_fill = real_base
    d.target_fill = real_base
    d.perf.underruns = 0           # section (a) used simulated underruns
    d.perf.skips_seen = 0
    d._underruns_handled = 0
    # (b) the normal fill (= latency) is the unchanged legacy 4095 frames on every platform; the larger ring is headroom only.
    var n: NitroDriveAudio = _make(false)
    await _frames(2)
    if n.base_fill != 4095 or n.ring_frames < 8191:
        _fail("Normal fill must stay 4095 frames inside a >= 8191 frame ring (got %d / %d)" % [n.base_fill,n.ring_frames])
        return
    n.queue_free()
    # (c) time budget: a refill that runs over its budget stops, once the ring holds the urgent minimum.
    d.deactivate()
    await _frames(2)
    # Pausing may leave a mixer quantum in flight. Hold the real consumer while
    # measuring the producer, then unlock before any assertion can return.
    AudioServer.lock()
    d.synth_player.stream_paused = true       # nothing is consumed while we measure
    d._budget_us = 1                           # (the prefill inside activate() uses the same budget)
    d.target_fill = real_base
    d.activate()
    var urgent: int = int(NitroDriveAudio.URGENT_FILL_S*22050.0)
    var fill: int = d.ring_frames-d.synth_playback.get_frames_available()
    AudioServer.unlock()
    if d.perf.refills_over_budget < 1 or fill < urgent or fill >= d.target_fill-NitroDriveAudio.BLOCK_FRAMES:
        _fail("A refill over its budget must stop once the urgent minimum is queued (fill %d, over %d)" % [fill,d.perf.refills_over_budget])
        return
    AudioServer.lock()
    d._budget_us = 100000
    d._refill()
    fill = d.ring_frames-d.synth_playback.get_frames_available()
    AudioServer.unlock()
    if fill < d.target_fill-NitroDriveAudio.BLOCK_FRAMES:
        _fail("With budget available the ring must reach its target (fill %d of %d)" % [fill,d.target_fill])
        return
    d.queue_free()
    await _frames(2)

    # 9) One tyre-slip rule for sound and marks.
    var th: float = NitroDriveAudio.SLIP_MARK_THRESHOLD
    var cases: Array = [
        [60.0,0.0,0.0,0.0],[60.0,7.9,0.0,0.0],[60.0,8.0,0.0,0.0],[60.0,10.0,0.0,th],[60.0,-10.0,0.0,th],
        [60.0,23.0,0.0,0.5],[60.0,38.0,0.0,1.0],[60.0,80.0,0.0,1.0],[60.0,0.0,0.5,0.6],[8.0,0.0,0.5,0.0],[60.0,30.0,0.5,22.0/30.0]]
    for c2 in cases:
        var got: float = NitroDriveAudio.tyre_slip_from(c2[0],c2[1],c2[2])
        if absf(got-float(c2[3])) > 1e-6:
            _fail("tyre_slip_from(%s) = %.4f, expected %.4f" % [str(c2.slice(0,3)),got,float(c2[3])])
            return
    # the marks rule of race.gd (NitroDriveModel.is_drifting: |angle| >= 10) is the threshold of the signal
    if NitroDriveAudio.tyre_slip_from(60.0,9.99,0.0) >= th or NitroDriveAudio.tyre_slip_from(60.0,10.0,0.0) < th:
        _fail("SLIP_MARK_THRESHOLD must be where the tyre marks start (10 degrees)")
        return
    var e: NitroDriveAudio = _make(false)
    await _frames(2)
    for i in range(30):
        e.drive_tick(90.0,25.0,1.0,0.0,false,1.0/60.0)
    if absf(e.tyre_slip-17.0/30.0) > 1e-6 or not e.is_tyre_slipping() or e.synth.squeal < 0.2:
        _fail("drive_tick must publish the slip that drives the squeal (slip %.3f squeal %.3f)" % [e.tyre_slip,e.synth.squeal])
        return
    e.drive_tick(90.0,0.0,1.0,0.0,false,1.0/60.0)
    if e.is_tyre_slipping() or e.tyre_slip != 0.0:
        _fail("Driving straight must clear the slip signal")
        return
    e.queue_free()
    await _frames(2)

    # 10) The overlay keeps its public switch.
    var was: bool = OVERLAY.enabled()
    OVERLAY.set_enabled(not was)
    var flipped: bool = OVERLAY.enabled() != was
    OVERLAY.set_enabled(was)
    if not flipped:
        _fail("The overlay switch must keep working")
        return
    if PERF.new().diagnosis() != "OK":
        _fail("A fresh perf record must read OK")
        return

    print("PASS: audio is created silent and unfed, activate() is explicit + idempotent + fades in, LOADING hold via the legacy hook, auto_activate=false honoured, pause/resume/silence/restart/deactivate/re-activate/free, fixed 368-frame blocks, budgeted refill, adaptive fill (never below legacy), perf counters + overlay lines, one tyre-slip rule")
    print("NOT RUN: real browser / device underrun behaviour (see docs/dev/handoffs/v0163-task04-audio.md), listening test")
    quit(0)
