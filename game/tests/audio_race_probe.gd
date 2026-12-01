extends Node
## Developer probe (not part of the automated suite): runs the REAL race scene
## on a terrain track and records frame timing, generator underruns and whether
## the engine is audible, for the three phases the owner reported on:
##   loading  = LOADING TRACK card up (terrain generated in slices)
##   idle     = car standing, engine idling
##   drive    = full throttle with steering swings (tyre squeal, shifts)
## It only uses the public surface that exists before and after the Task 04
## change (sfx.synth_player / sfx.synth_playback), so the same probe measures
## the old and the new lifecycle. Output lines start with "NW_PROBE".
## Runs as the main scene of a scratch Web export or windowed:
##   xvfb-run godot --path game res://tests/audio_race_probe.tscn
## Optional user args (after --): car=red|white|blue  track=res://tracks/x.json
##   idle=8  drive=12  bench=1 (also run the synth CPU benchmark afterwards)
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const SYNTH = preload("res://scripts/audio/engine_synth.gd")
const STYLE = preload("res://scripts/ui/hud_style.gd")

var race: Node3D
var sfx: Node
var phase: String = "loading"
var phase_t0: int = 0
var t0: int = 0
var idle_s: float = 8.0
var drive_s: float = 12.0
var do_bench: bool = false
var variant: String = "red"
var track_path: String = "res://tracks/fuji_speedway_short.json"
var stats: Dictionary = {}
var last_skips: int = 0
var last_print: int = 0
var done: bool = false
var steer_t: float = 0.0
var last_us: int = 0
var shot_path: String = ""
var overlay_on: bool = false

func _ready() -> void:
    var args: PackedStringArray = OS.get_cmdline_user_args()
    if OS.has_feature("web"):
        # Web builds take the options from the page URL: index.html?idle=8&drive=12&bench=1
        for pair in str(JavaScriptBridge.eval("window.location.search.replace('?','')")).split("&"):
            args.append(pair)
    for a in args:
        var kv: PackedStringArray = a.split("=")
        if kv.size() == 2:
            match kv[0]:
                "car": variant = kv[1]
                "track": track_path = kv[1]
                "idle": idle_s = float(kv[1])
                "drive": drive_s = float(kv[1])
                "bench": do_bench = kv[1] == "1"
                "shot": shot_path = kv[1]          # save a screenshot at the end of the drive phase (native)
                "overlay": overlay_on = kv[1] == "1"   # AUDIO DEBUG OVERLAY on for this run (restored afterwards)
    STYLE.vol_music = 0.0
    if overlay_on:
        load("res://scripts/ui/audio_debug_overlay.gd").set_enabled(true)
    ProjectSettings.set_setting("nitro/car_variant",variant)
    ProjectSettings.set_setting("nitro/selected_track",track_path)
    t0 = Time.get_ticks_msec()
    phase_t0 = t0
    race = (load("res://scenes/race.tscn") as PackedScene).instantiate()
    add_child(race)
    sfx = race.get("sfx")
    print("NW_PROBE start platform=%s web=%s threads=%s car=%s track=%s mix_rate=%d output_latency_ms=%.1f" % [
        OS.get_name(),str(OS.has_feature("web")),str(OS.has_feature("threads")),variant,track_path,
        int(AudioServer.get_mix_rate()),AudioServer.get_output_latency()*1000.0])

## Web only: the driver script (docs/dev/handoffs/v0163-task04-evidence/web_probe.js) taps the browser's
## real audio output with a worklet that counts silent 128-sample quanta. Empty elsewhere.
func _out_tap() -> Dictionary:
    if not OS.has_feature("web"):
        return {}
    var raw: Variant = JSON.parse_string(str(JavaScriptBridge.eval("JSON.stringify(window.__det || {})")))
    return raw if raw is Dictionary else {}

func _tap_line(label: String, before: Dictionary, after: Dictionary) -> String:
    if after.is_empty():
        return ""
    var q: int = int(after.get("q",0))-int(before.get("q",0))
    var sil: int = int(after.get("sil",0))-int(before.get("sil",0))
    var runs: int = int(after.get("runs",0))-int(before.get("runs",0))
    return "NW_PROBE output_tap %s quanta=%d silent_quanta=%d (%.1f%%) silent_runs=%d longest_silence_ms=%.0f" % [
        label,q,sil,100.0*float(sil)/maxf(float(q),1.0),runs,float(int(after.get("maxrun",0)))*128.0/44100.0*1000.0]

var tap_marks: Dictionary = {}

func _stat(name: String) -> Dictionary:
    if not stats.has(name):
        stats[name] = {"frames":0,"dt":[],"skips":0,"audible_frames":0,"min_avail":999999,
            "cap":0,"avail_sum":0.0,"seconds":0.0,"max_avail":0,"consumed":0,"mix_gap_max":0.0,"mix_gap_over":0}
    return stats[name]

func _loading() -> bool:
    var track: Variant = race.get("track")
    if track == null:
        return true
    return not (track.get("pending_terrain") as Dictionary).is_empty() or not race.is_physics_processing()

func _process(_engine_delta: float) -> void:
    if done or race == null:
        return
    # Godot clamps the delta it hands to _process when frames get very long;
    # the wall-clock gap between frames is the real frame time.
    var now_us: int = Time.get_ticks_usec()
    var delta: float = float(now_us-last_us)/1000000.0 if last_us > 0 else 0.0
    last_us = now_us
    sfx = race.get("sfx")
    var now: int = Time.get_ticks_msec()
    if phase == "loading" and not _loading():
        _enter("idle")
    elif phase == "idle" and float(now-phase_t0)/1000.0 >= idle_s:
        _enter("drive")
    elif phase == "drive" and float(now-phase_t0)/1000.0 >= drive_s:
        _finish()
        return
    if phase == "drive":
        steer_t += delta
        var steer: float = sin(steer_t*2.2)
        for a in ["steer_left","steer_right"]:
            Input.action_release(a)
        if steer < 0.0:
            Input.action_press("steer_left",-steer)
        else:
            Input.action_press("steer_right",steer)
        Input.action_press("throttle",1.0)
    var st: Dictionary = _stat(phase)
    st["frames"] += 1
    st["seconds"] += delta
    (st["dt"] as Array).append(delta)
    # Time since the audio driver last mixed: on single-threaded Web it is mixed
    # on the main thread, so a long frame shows up here as a gap in the output.
    var gap: float = AudioServer.get_time_since_last_mix()
    st["mix_gap_max"] = maxf(st["mix_gap_max"],gap)
    if gap > maxf(AudioServer.get_output_latency(),0.02):
        st["mix_gap_over"] += 1
    if sfx != null:
        var player: AudioStreamPlayer = sfx.get("synth_player")
        var pb: AudioStreamGeneratorPlayback = sfx.get("synth_playback")
        # Audible = the engine is started (before Task 04: always), the player is running and not paused,
        # and its volume is not at the silent floor.
        var started: bool = bool(sfx.call("is_active")) if sfx.has_method("is_active") else true
        if player != null and started and player.playing and not player.stream_paused and player.volume_db > -45.0:
            st["audible_frames"] += 1
        if pb != null:
            var gen: AudioStreamGenerator = player.stream as AudioStreamGenerator
            var cap: int = int(gen.buffer_length*gen.mix_rate)
            var avail: int = pb.get_frames_available()
            st["cap"] = cap
            st["min_avail"] = mini(st["min_avail"],avail)
            st["max_avail"] = maxi(st["max_avail"],avail)
            st["avail_sum"] += float(avail)
            if sfx.get("perf") != null:
                st["consumed"] = int(sfx.get("perf").get("consumed_total"))
            else:
                st["consumed"] += avail          # legacy: the ring was topped up to full every frame
            var sk: int = pb.get_skips()
            # Before Task 04 the generator ran from creation. Afterwards it is registered but unfed until
            # activate(): its empty-ring skips are silent by design, so only count them once the engine is started.
            if started:
                st["skips"] += sk-last_skips
            last_skips = sk
    if now-last_print >= 2000:
        last_print = now
        print("NW_PROBE tick phase=%s t=%.1fs fps=%d skips=%d frame_ms=%.0f" % [phase,float(now-t0)/1000.0,Engine.get_frames_per_second(),last_skips,delta*1000.0])

func _enter(next: String) -> void:
    var tap_now: Dictionary = _out_tap()
    tap_marks[phase] = [tap_marks.get("_last",{}),tap_now]
    tap_marks["_last"] = tap_now
    phase = next
    phase_t0 = Time.get_ticks_msec()
    print("NW_PROBE phase %s at %.2fs" % [next,float(phase_t0-t0)/1000.0])

func _summary(name: String) -> String:
    var st: Dictionary = stats.get(name,{})
    if st.is_empty() or int(st["frames"]) == 0:
        return "NW_PROBE result phase=%s frames=0" % name
    var dts: Array = st["dt"]
    var sorted: Array = dts.duplicate()
    sorted.sort()
    var n: int = sorted.size()
    var avg: float = float(st["seconds"])/float(n)
    var avail_avg: float = float(st["avail_sum"])/float(n)
    var line: String = "NW_PROBE result phase=%s secs=%.2f frames=%d frame_ms_avg=%.2f p95=%.2f p99=%.2f max=%.2f over_50ms=%d over_120ms=%d" % [
        name,float(st["seconds"]),n,avg*1000.0,sorted[mini(n-1,int(float(n)*0.95))]*1000.0,
        sorted[mini(n-1,int(float(n)*0.99))]*1000.0,sorted[n-1]*1000.0,_count_over(dts,0.05),_count_over(dts,0.12)]
    var ring: int = int(st["max_avail"])   # real ring size: Godot rounds the buffer up to a power of two
    line += " audible_frames=%d/%d underruns=%d ring_frames=%d min_fill_pct=%.0f avg_fill_pct=%.0f consumed_per_s=%.0f" % [
        int(st["audible_frames"]),n,int(st["skips"]),ring,
        100.0*(1.0-float(st["max_avail"])/maxf(float(ring),1.0)),100.0*(1.0-avail_avg/maxf(float(ring),1.0)),
        float(st["consumed"])/maxf(float(st["seconds"]),0.001)]
    line += " mix_gap_max_ms=%.0f mix_gaps_over_latency=%d output_latency_ms=%.0f" % [float(st["mix_gap_max"])*1000.0,
        int(st["mix_gap_over"]),AudioServer.get_output_latency()*1000.0]
    return line

func _count_over(dts: Array, limit: float) -> int:
    var c: int = 0
    for d in dts:
        if d > limit:
            c += 1
    return c

func _finish() -> void:
    if shot_path != "":
        await get_tree().process_frame
        get_viewport().get_texture().get_image().save_png(shot_path)
    if overlay_on:
        load("res://scripts/ui/audio_debug_overlay.gd").set_enabled(false)
    for a in ["steer_left","steer_right","throttle"]:
        Input.action_release(a)
    tap_marks[phase] = [tap_marks.get("_last",{}),_out_tap()]
    for p in ["loading","idle","drive"]:
        print(_summary(p))
        if tap_marks.has(p):
            var tl: String = _tap_line(p,tap_marks[p][0],tap_marks[p][1])
            if tl != "":
                print(tl)
    if sfx != null and sfx.get("perf") != null:
        print("NW_PROBE perf %s" % str(sfx.call("perf_report")))
        print("NW_PROBE lifecycle active=%s activation_delay_s=%.2f" % [str(sfx.call("is_active")),float(sfx.get("activation_delay_s"))])
    if do_bench:
        for c in ["red","blue","white"]:
            print("NW_PROBE bench car=%s ms_per_audio_second=%.1f" % [c,SYNTH.benchmark(CARS.engine(c),1.0)])
    print("NW_PROBE_DONE")
    done = true
    if OS.has_feature("web"):
        JavaScriptBridge.eval("window.__nw_probe_done = true;")
    else:
        get_tree().quit(0)
