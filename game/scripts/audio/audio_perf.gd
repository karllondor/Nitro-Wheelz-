extends RefCounted
class_name NitroAudioPerf
## Audio performance accounting for the procedural car audio (Task 04, v0.1.63).
## Cheap enough to stay on all the time (two clock reads per synthesised block
## and a few additions per frame); the percentile maths only runs when a
## snapshot is asked for (the DEVELOPER > AUDIO DEBUG OVERLAY, a few times a
## second). Owns no nodes and touches no audio state: drive_audio.gd feeds it.
##
## What it tells apart (see docs/dev/handoffs/v0163-task04-audio.md):
##  * SYNTH COST   - CPU time spent in NitroEngineSynth.render() per block and
##                   per second of audio (the part audio adds to every frame);
##  * RING UNDERRUN- the generator ring ran dry (AudioStreamGeneratorPlayback
##                   skips): the game thread did not refill in time;
##  * DRIVER STARVATION - the audio driver consumed less than real time from the
##                   ring (< 100 %). On the single-threaded Web export the driver
##                   is mixed on the main thread, once per frame and for a fixed
##                   chunk, so any frame longer than that chunk is a gap in the
##                   output while the ring itself never underruns. This is the
##                   Web stutter mechanism measured in Task 04.
const WINDOW: int = 240            # blocks / frames kept for percentiles
const RATE_WINDOW_S: float = 1.0   # window of the consumed-per-second rate
const SLOW_FRAME_MS: float = 25.0  # a frame longer than this is "slow" (< 40 fps)
const VERY_SLOW_FRAME_MS: float = 50.0

var sample_rate: float = 22050.0

# --- synthesis cost (per block) ---
var _synth_ms := PackedFloat32Array()
var _synth_i: int = 0
var synth_blocks: int = 0
var synth_frames: int = 0
var synth_us_total: int = 0
var synth_ms_last: float = 0.0
var synth_ms_max: float = 0.0
var synth_frames_per_ms_last: float = 0.0

# --- per-frame accounting ---
var _frame_ms := PackedFloat32Array()
var _frame_i: int = 0
var frames: int = 0
var frame_ms_last: float = 0.0
var frame_ms_max: float = 0.0
var slow_frames: int = 0
var very_slow_frames: int = 0
var _last_frame_us: int = 0
var audio_ms_in_frame: float = 0.0       # synthesis + push time of the current frame
var audio_ms_in_frame_max: float = 0.0
var _frame_audio_sum_ms: float = 0.0

# --- ring / driver ---
var ring_frames: int = 0                 # real capacity of the generator ring (power of two - 1)
var target_fill_frames: int = 0
var fill_frames: int = 0                 # frames queued after the last refill
var min_fill_frames: int = 1 << 30       # lowest fill seen right before a refill
var underruns: int = 0                   # generator skips (ring ran dry)
var underrun_frame: int = -1             # frames-counter value of the last underrun
var last_underrun_frame_ms: float = 0.0  # length of the frame in which it happened
var refill_blocks_total: int = 0
var refill_frames_total: int = 0
var refills_over_budget: int = 0
var consumed_total: int = 0               # frames the driver has taken from the ring since activation
var consumed_per_frame_max: int = 0      # most the driver took from the ring in one frame
var _rate_t: float = 0.0
var _rate_consumed: int = 0
var consume_ratio: float = 1.0           # driver consumption vs real time, last full window
var consume_ratio_min: float = 1.0
var _after_refill_free: int = -1
var _last_refill_us: int = 0
var skips_seen: int = 0
var growth_events: int = 0

# --- identity (set once by drive_audio) ---
var platform: String = ""
var web: bool = false
var threads: bool = false
var mix_rate: float = 0.0
var output_latency_ms: float = 0.0

var _snap_us: int = 0
var _snap_lines := PackedStringArray()
var _log_us: int = 0

func _init(rate: float = 22050.0) -> void:
    sample_rate = rate
    _synth_ms.resize(WINDOW)
    _frame_ms.resize(WINDOW)
    platform = OS.get_name()
    web = OS.has_feature("web")
    threads = OS.has_feature("threads")
    refresh_device()

func refresh_device() -> void:
    mix_rate = AudioServer.get_mix_rate()
    output_latency_ms = AudioServer.get_output_latency()*1000.0

## Called once per frame, first thing in _process. Uses the wall clock: the
## delta Godot hands to _process is clamped when frames get very long.
func begin_frame(now_us: int) -> void:
    if _last_frame_us > 0:
        var ms: float = float(now_us-_last_frame_us)/1000.0
        frame_ms_last = ms
        _frame_ms[_frame_i] = ms
        _frame_i = (_frame_i+1) % WINDOW
        frames += 1
        frame_ms_max = maxf(frame_ms_max,ms)
        if ms > SLOW_FRAME_MS:
            slow_frames += 1
        if ms > VERY_SLOW_FRAME_MS:
            very_slow_frames += 1
        _rate_t += ms/1000.0
        if _rate_t >= RATE_WINDOW_S:
            consume_ratio = float(_rate_consumed)/maxf(_rate_t,0.001)/sample_rate
            consume_ratio_min = minf(consume_ratio_min,consume_ratio)
            _rate_t = 0.0
            _rate_consumed = 0
    _last_frame_us = now_us
    audio_ms_in_frame = 0.0

## The frame loop was idle (audio not active / paused): restart the rate window
## so a pause or the loading screen is not counted as starvation.
func suspend() -> void:
    _last_frame_us = 0
    _rate_t = 0.0
    _rate_consumed = 0
    _after_refill_free = -1

## One refill is about to run: free = frames the ring can take, skips = the
## generator's own underrun counter.
func begin_refill(free: int, skips: int, ring: int, target: int) -> void:
    ring_frames = ring
    target_fill_frames = target
    var now_us: int = Time.get_ticks_usec()
    if skips > skips_seen:
        underruns += skips-skips_seen
        underrun_frame = frames
        # the refill gap that let the ring run dry (the length of the frame that starved it)
        last_underrun_frame_ms = float(now_us-_last_refill_us)/1000.0 if _last_refill_us > 0 else frame_ms_last
        skips_seen = skips
    _last_refill_us = now_us
    if _after_refill_free >= 0:
        var consumed: int = maxi(0,free-_after_refill_free)
        _rate_consumed += consumed
        consumed_total += consumed
        consumed_per_frame_max = maxi(consumed_per_frame_max,consumed)
    min_fill_frames = mini(min_fill_frames,ring-free)

func record_block(frames_n: int, usec: int) -> void:
    var ms: float = float(usec)/1000.0
    _synth_ms[_synth_i] = ms
    _synth_i = (_synth_i+1) % WINDOW
    synth_blocks += 1
    synth_frames += frames_n
    synth_us_total += usec
    synth_ms_last = ms
    synth_ms_max = maxf(synth_ms_max,ms)
    audio_ms_in_frame += ms

func end_refill(free_after: int, ring: int, blocks: int, pushed: int, over_budget: bool, total_us: int) -> void:
    _after_refill_free = free_after
    fill_frames = ring-free_after
    refill_blocks_total += blocks
    refill_frames_total += pushed
    if over_budget:
        refills_over_budget += 1
    audio_ms_in_frame = maxf(audio_ms_in_frame,float(total_us)/1000.0)
    audio_ms_in_frame_max = maxf(audio_ms_in_frame_max,audio_ms_in_frame)
    _frame_audio_sum_ms += audio_ms_in_frame

## The generator's skip counter also counts the silent, unfed time before
## activation; start counting from the value at activation.
func rebase_skips(skips: int) -> void:
    skips_seen = skips

func note_growth() -> void:
    growth_events += 1

# ---------------------------------------------------------------- reporting

static func _stats(arr: PackedFloat32Array, count: int) -> Dictionary:
    var n: int = mini(count,arr.size())
    if n <= 0:
        return {"avg":0.0,"p95":0.0,"max":0.0}
    var tmp: PackedFloat32Array = arr.slice(0,n) if count < arr.size() else arr.duplicate()
    var sum: float = 0.0
    for v in tmp:
        sum += v
    tmp.sort()
    return {"avg":sum/float(n),"p95":tmp[mini(n-1,int(float(n)*0.95))],"max":tmp[n-1]}

## Synthesis cost: ms per block, ms per second of audio, share of one core.
func synth_cost() -> Dictionary:
    var st: Dictionary = _stats(_synth_ms,synth_blocks)
    var per_s: float = 0.0
    if synth_frames > 0:
        per_s = float(synth_us_total)/1000.0/(float(synth_frames)/sample_rate)
    var avg_block_frames: float = float(synth_frames)/maxf(float(synth_blocks),1.0)
    return {"avg_block_ms":st["avg"],"p95_block_ms":st["p95"],"max_block_ms":synth_ms_max,
        "ms_per_audio_second":per_s,"core_share_pct":per_s/10.0,"avg_block_frames":avg_block_frames,"blocks":synth_blocks}

func frame_cost() -> Dictionary:
    var st: Dictionary = _stats(_frame_ms,frames)
    return {"avg_ms":st["avg"],"p95_ms":st["p95"],"max_ms_window":st["max"],"max_ms":frame_ms_max,
        "slow":slow_frames,"very_slow":very_slow_frames,"frames":frames}

## The last `count` frame times (ms), oldest first, for the overlay graph.
func frame_history(count: int = 120) -> PackedFloat32Array:
    var n: int = mini(mini(count,WINDOW),frames)
    var out := PackedFloat32Array()
    out.resize(n)
    for i in range(n):
        out[i] = _frame_ms[(_frame_i-n+i+WINDOW*2) % WINDOW]
    return out

## What the driver can take per frame, in milliseconds of audio.
func driver_quantum_ms() -> float:
    return float(consumed_per_frame_max)/sample_rate*1000.0

## One-word verdict for the overlay / log.
func diagnosis() -> String:
    if underruns > 0 and underrun_frame >= 0 and frames-underrun_frame < 240:
        return "RING UNDERRUN %d (last after a %.0f ms gap)" % [underruns,last_underrun_frame_ms]
    if frames > 120 and consume_ratio < 0.9:
        return "DRIVER STARVED: only %.0f%% of real time consumed, frames %.0f ms (driver takes ~%.0f ms of audio per frame)" % [
            consume_ratio*100.0,frame_ms_last,driver_quantum_ms()]
    return "OK"

## Everything as one dictionary (probes, logs, tests).
func snapshot() -> Dictionary:
    var s: Dictionary = synth_cost()
    var f: Dictionary = frame_cost()
    return {"platform":platform,"web":web,"threads":threads,"mix_rate":mix_rate,"output_latency_ms":output_latency_ms,
        "synth":s,"frame":f,"ring_frames":ring_frames,"target_fill_frames":target_fill_frames,"fill_frames":fill_frames,
        "min_fill_frames":min_fill_frames if min_fill_frames < (1 << 30) else 0,"underruns":underruns,
        "consume_ratio":consume_ratio,"consume_ratio_min":consume_ratio_min,"driver_quantum_ms":driver_quantum_ms(),
        "refills_over_budget":refills_over_budget,"growth_events":growth_events,"audio_ms_in_frame_max":audio_ms_in_frame_max,
        "audio_frame_avg_ms":_frame_audio_sum_ms/maxf(float(frames),1.0),"diagnosis":diagnosis()}

func report() -> String:
    var s: Dictionary = snapshot()
    var sy: Dictionary = s["synth"]
    var fr: Dictionary = s["frame"]
    return ("synth %.3f ms/block (p95 %.3f max %.3f) = %.1f ms per audio s (%.1f%% core) | frame avg %.1f p95 %.1f max %.0f ms, slow>%dms %d, >%dms %d | "
        + "ring %d fill %d min %d target %d | underruns %d | driver %.0f%% (min %.0f%%) quantum %.0f ms | %s | %s %s latency %.0f ms") % [
        sy["avg_block_ms"],sy["p95_block_ms"],sy["max_block_ms"],sy["ms_per_audio_second"],sy["core_share_pct"],
        fr["avg_ms"],fr["p95_ms"],fr["max_ms"],int(SLOW_FRAME_MS),slow_frames,int(VERY_SLOW_FRAME_MS),very_slow_frames,
        ring_frames,fill_frames,s["min_fill_frames"],target_fill_frames,underruns,consume_ratio*100.0,consume_ratio_min*100.0,
        s["driver_quantum_ms"],s["diagnosis"],platform,"web" if web else "native",output_latency_ms]

## Overlay lines, refreshed at 4 Hz at most. A leading "!" marks a problem.
func lines(render_stats: Dictionary = {}) -> PackedStringArray:
    var now: int = Time.get_ticks_usec()
    if now-_snap_us < 250000 and not _snap_lines.is_empty():
        return _snap_lines
    _snap_us = now
    refresh_device()
    var s: Dictionary = snapshot()
    var sy: Dictionary = s["synth"]
    var fr: Dictionary = s["frame"]
    var out: PackedStringArray = []
    out.append("PERF  %s%s  mix %d Hz  driver latency %.0f ms  threads %s" % [platform,
        " (WEB)" if web else "",int(mix_rate),output_latency_ms,"yes" if threads else "no"])
    out.append("SYNTH %.2f ms/block (p95 %.2f, max %.2f)  %.1f ms per audio s = %.1f%% of a core  %d frames/block" % [
        sy["avg_block_ms"],sy["p95_block_ms"],sy["max_block_ms"],sy["ms_per_audio_second"],sy["core_share_pct"],int(sy["avg_block_frames"])])
    var ring_pct: float = 100.0*float(fill_frames)/maxf(float(ring_frames),1.0)
    out.append("RING  fill %d/%d (%.0f%%)  target %d  lowest %d  = %.0f ms buffered  growth x%d" % [
        fill_frames,ring_frames,ring_pct,target_fill_frames,s["min_fill_frames"],float(fill_frames)/sample_rate*1000.0,growth_events])
    var under: String = "UNDERRUNS %d" % underruns
    if underruns > 0:
        under = "!"+under+" (last after a %.0f ms gap)" % last_underrun_frame_ms
    out.append(under+"   DRIVER takes %.0f%% of real time (worst %.0f%%), ~%.0f ms per frame" % [
        consume_ratio*100.0,consume_ratio_min*100.0,driver_quantum_ms()])
    var fl: String = "FRAME avg %.1f  p95 %.1f  max %.0f ms   audio %.2f ms/frame (max %.1f)   slow>%d ms: %d  >%d ms: %d" % [
        fr["avg_ms"],fr["p95_ms"],fr["max_ms"],s["audio_frame_avg_ms"],audio_ms_in_frame_max,int(SLOW_FRAME_MS),slow_frames,
        int(VERY_SLOW_FRAME_MS),very_slow_frames]
    out.append(("!" if slow_frames > 0 and float(fr["p95_ms"]) > SLOW_FRAME_MS else "")+fl)
    if not render_stats.is_empty():
        out.append("RENDER %d fps  draw calls %d  objects %d  primitives %dk  process %.1f ms  physics %.1f ms" % [
            int(render_stats["fps"]),int(render_stats["draw_calls"]),int(render_stats["objects"]),int(render_stats["primitives"])/1000,
            float(render_stats["process_ms"]),float(render_stats["physics_ms"])])
    var dx: String = str(s["diagnosis"])
    out.append(("!" if dx != "OK" else "")+"VERDICT "+dx)
    _snap_lines = out
    return out

## Render statistics for the overlay: what the renderer is costing while the
## audio is (or is not) starving.
static func render_stats() -> Dictionary:
    return {"fps":Engine.get_frames_per_second(),
        "draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
        "objects":Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
        "primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
        "process_ms":Performance.get_monitor(Performance.TIME_PROCESS)*1000.0,
        "physics_ms":Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0}

## One console line per `every_s` seconds (browser console on Web, stdout on
## native) so an overlay run can be captured without a screenshot.
func log_line(every_s: float = 2.0) -> void:
    var now: int = Time.get_ticks_usec()
    if float(now-_log_us)/1000000.0 < every_s:
        return
    _log_us = now
    print("NW_AUDIO "+report())

## CPU cost of the engine synth for each car profile on THIS device.
static func audio_benchmark() -> String:
    var synth = load("res://scripts/audio/engine_synth.gd")
    var cars = load("res://scripts/vehicles/car_catalog.gd")
    var lines: PackedStringArray = []
    for v in ["red","blue"]:
        var ms: float = synth.benchmark(cars.engine(v),1.0)
        lines.append("%s: %.1f ms per second of audio (%.1f%% of one core)" % [
            str(cars.engine(v).get("layout","?")),ms,ms/10.0])
    return "\n".join(lines)
