extends Node
class_name NitroDriveAudio
## Car audio: everything comes from the procedural synth (engine, tyre
## squeal, wall scrape, impacts) - no recorded sound effects (v0.1.21: the
## recorded pack was removed at the owner's request, the synth-only sound
## was preferred). The engine voice follows the car profile (Lada I4 /
## RYU-32 V8) through synth.apply_profile(); race.gd feeds the driving state.
##
## v0.1.63 (Task 04) LIFECYCLE - the engine no longer starts when the node is
## created. Before: playback began in _ready(), while race.gd was still
## building the scene and generating the terrain on the main thread, so the
## engine was audible and stuttering behind the LOADING TRACK card (the ring
## ran dry for seconds). Now:
##   1. CONFIGURED  new() + add_child(): synth, player and generator exist and
##                  are configured (configure_engine / synth.apply_profile).
##                  The player is registered (so stream_paused / playing keep
##                  their meaning) but its volume is off, nothing is fed to
##                  the generator and nothing is synthesised: silent, no CPU.
##   2. (track generation completes, the race scene is ready)
##   3. ACTIVE      activate(): playback starts, the ring is pre-filled with
##                  the idle engine and the volume fades in over FADE_IN_S.
##   deactivate() returns to CONFIGURED (silent, state kept).
## race.gd should call `sfx.auto_activate = false` right after creating the
## node and `sfx.activate()` once the track is generated. Until it does, the
## node activates itself when its parent race scene has no terrain pending
## (the hook below), so the unchanged race.gd also stops playing during
## LOADING TRACK. See docs/dev/handoffs/v0163-task04-audio.md.
const SYNTH = preload("res://scripts/audio/engine_synth.gd")
const ASTRA = preload("res://scripts/audio/astra_engine_synth.gd")
const STYLE = preload("res://scripts/ui/hud_style.gd")
const PERF = preload("res://scripts/audio/audio_perf.gd")

enum State { CONFIGURED, ACTIVE }

## Emitted once playback has really started / has been stopped again.
signal activated
signal deactivated

## The synth is always rendered in blocks of this size (1/60 s at 22.05 kHz).
## render() derives some slow modulation per call, so a fixed block keeps the
## sound identical at 15, 30 and 60 fps (it used to depend on the frame rate).
const BLOCK_FRAMES: int = 368
const FADE_IN_S: float = 0.35
const VOLUME_DB: float = -8.0          # engine player volume (unchanged)
const SILENT_DB: float = -60.0
## Generator ring. Godot rounds buffer_length up to a power of two:
## 0.12 s -> 4095 frames (186 ms, the pre-0.1.63 ring), 0.30 s -> 8191 frames
## (371 ms). The ring is now the larger one on every platform, but the normal
## FILL stays at the legacy 4095 frames, so latency is unchanged; the extra
## room is only used after an underrun (adaptive target fill, see
## _adapt_target()). With the old ring a slow-frame device (~10 fps) kept
## underrunning because there was nowhere to grow.
const BUFFER_S: float = 0.30
const LEGACY_FILL_FRAMES: int = 4095    # fill level every build used before 0.1.63
const URGENT_FILL_S: float = 0.05       # below this the refill ignores its time budget
const BUDGET_US_NATIVE: int = 6000
const BUDGET_US_WEB: int = 8000
const GROWTH: float = 1.5               # target fill growth after an underrun
const CALM_S: float = 30.0              # underrun-free seconds before the fill shrinks again
## Tyre slip: the same rule that drives the squeal (see tyre_slip_from()).
const SLIP_ANGLE_START_DEG: float = 8.0
const SLIP_ANGLE_SPAN_DEG: float = 30.0
## slip value at which the tyre marks start in race.gd (|drift angle| >= 10 deg).
const SLIP_MARK_THRESHOLD: float = (10.0-SLIP_ANGLE_START_DEG)/SLIP_ANGLE_SPAN_DEG

var synth: NitroEngineSynth
var synth_player: AudioStreamPlayer
var synth_playback: AudioStreamGeneratorPlayback
var synth_muted: bool = false
var audio_paused: bool = false
var perf: PERF
## true (default): the node starts itself when its host race scene has no
## terrain pending. race.gd sets false and calls activate() itself.
var auto_activate: bool = true
var state: int = State.CONFIGURED
## Seconds between creating the node and the engine actually starting
## (diagnostics: shows how long the loading hold lasted).
var activation_delay_s: float = 0.0
var ring_frames: int = 0
var target_fill: int = 0
var base_fill: int = 0

var _tyre_slip: float = 0.0
## Read-only: 0..1 tyre slip of the last drive_tick(); 0 at rest.
var tyre_slip: float:
    get: return _tyre_slip

var _created_us: int = 0
var _fade_t: float = 1.0
var _budget_us: int = BUDGET_US_NATIVE
var _underruns_handled: int = 0
var _clean_since_us: int = 0
var _log_perf: bool = false

## The experiment branch uses Astra in races and the garage. The comparison
## flag also selects the voice measured by the Developer audio benchmark.
static func create_synth() -> NitroEngineSynth:
    if OS.get_cmdline_user_args().has("--baseline-engine"):
        return SYNTH.new()
    return ASTRA.new()

static func benchmark_voice(profile: Dictionary, at_rpm: float, at_load: float) -> float:
    var voice := create_synth()
    voice.apply_profile(profile)
    voice.rpm = at_rpm if at_rpm > 0.0 else voice.idle_rpm
    voice.target_rpm = voice.rpm
    voice.load = at_load
    voice.squeal = 0.5 if at_load > 0.5 else 0.0
    var frames_left := int(SYNTH.SAMPLE_RATE)
    var started := Time.get_ticks_usec()
    while frames_left > 0:
        var count := mini(BLOCK_FRAMES, frames_left)
        voice.render(count)
        frames_left -= count
    return (Time.get_ticks_usec() - started) / 1000.0

func _ready() -> void:
    _created_us = Time.get_ticks_usec()
    synth = create_synth()
    perf = PERF.new(SYNTH.SAMPLE_RATE)
    synth_player = AudioStreamPlayer.new()
    synth_player.name = "Synth engine"
    synth_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
    var generator := AudioStreamGenerator.new()
    generator.mix_rate = SYNTH.SAMPLE_RATE
    generator.buffer_length = BUFFER_S
    _budget_us = BUDGET_US_WEB if OS.has_feature("web") else BUDGET_US_NATIVE
    synth_player.stream = generator
    synth_player.volume_db = SILENT_DB
    add_child(synth_player)
    # Registered but silent and unfed until activate() (see the lifecycle note
    # at the top). The empty generator costs nothing and cannot be heard.
    synth_player.play()
    synth_playback = synth_player.get_stream_playback() as AudioStreamGeneratorPlayback
    if synth_playback != null:
        ring_frames = synth_playback.get_frames_available()    # empty ring: the true capacity
        base_fill = mini(ring_frames,LEGACY_FILL_FRAMES)
        target_fill = base_fill
    _log_perf = load("res://scripts/ui/audio_debug_overlay.gd").enabled()

func _exit_tree() -> void:
    # Release the generator playback with the node (no leak at shutdown).
    synth_playback = null
    state = State.CONFIGURED
    if synth_player != null:
        synth_player.stop()
        synth_player.stream = null

# ------------------------------------------------------------------ lifecycle

## Configure the engine voice while the node is still silent (same as
## synth.apply_profile(); kept so the hook order reads naturally in race.gd).
func configure_engine(engine_profile: Dictionary) -> void:
    if synth != null:
        synth.apply_profile(engine_profile)

func is_active() -> bool:
    return state == State.ACTIVE

## START THE ENGINE. Call once the track is generated and the race scene is
## ready. Idempotent: returns true only on the call that really started it.
## Needs the node inside the tree. A mute / pause requested earlier stays
## honoured (the player stays paused in that case).
func activate() -> bool:
    if state == State.ACTIVE or synth == null or synth_player == null or synth_playback == null or not is_inside_tree():
        return false
    auto_activate = false
    state = State.ACTIVE
    activation_delay_s = float(Time.get_ticks_usec()-_created_us)/1000000.0
    synth_player.volume_db = SILENT_DB if FADE_IN_S > 0.0 else VOLUME_DB
    _fade_t = 0.0 if FADE_IN_S > 0.0 else 1.0
    target_fill = base_fill
    _underruns_handled = 0
    _clean_since_us = Time.get_ticks_usec()
    perf.suspend()
    perf.refresh_device()
    perf.rebase_skips(synth_playback.get_skips())
    _refill()     # the idle engine is already queued when the next mix runs
    activated.emit()
    return true

## Back to silent without losing the configuration (leaving the race, an
## explicit stop). The node can be activated again.
func deactivate() -> void:
    auto_activate = false
    if state != State.ACTIVE:
        return
    state = State.CONFIGURED
    if synth_player != null:
        # A fresh, empty playback: whatever was queued must not play out.
        synth_player.stop()
        synth_player.volume_db = SILENT_DB
        synth_player.play()
        synth_player.stream_paused = audio_paused or synth_muted
        synth_playback = synth_player.get_stream_playback() as AudioStreamGeneratorPlayback
    perf.suspend()
    deactivated.emit()

## Legacy-compatible hook: true when the host race scene has finished
## generating its terrain. A host without terrain loading (tests, garage) is
## always ready.
func _host_ready() -> bool:
    var host: Node = get_parent()
    if host == null:
        return true
    var track: Variant = host.get("track")
    if track is Object:
        var pending: Variant = (track as Object).get("pending_terrain")
        if pending is Dictionary and not (pending as Dictionary).is_empty():
            return false
    return true

# ------------------------------------------------------------------ per frame

func _process(_delta: float) -> void:
    if synth == null:
        return
    # Player mix (settings sliders): engine, tyres, effects.
    synth.engine_gain = STYLE.vol_engine
    synth.tyre_gain = STYLE.vol_tyres
    synth.fx_gain = STYLE.vol_fx
    if state == State.CONFIGURED:
        if auto_activate and _host_ready():
            activate()
        return
    if synth_playback == null:
        return
    var now_us: int = Time.get_ticks_usec()
    if synth_muted or audio_paused:
        perf.suspend()
        return
    perf.begin_frame(now_us)
    if _fade_t < 1.0:
        _fade_t = minf(1.0,_fade_t+perf.frame_ms_last/1000.0/FADE_IN_S) if perf.frame_ms_last > 0.0 else _fade_t
        synth_player.volume_db = lerpf(SILENT_DB,VOLUME_DB,_fade_t*_fade_t)
    _refill()
    if _log_perf:
        perf.log_line()

## Keep the generator ring at its target fill, in whole BLOCK_FRAMES blocks,
## inside a time budget. A partial block is only rendered when the ring is
## close to empty.
func _refill() -> void:
    var pb: AudioStreamGeneratorPlayback = synth_playback
    var free: int = pb.get_frames_available()
    perf.begin_refill(free,pb.get_skips(),ring_frames,target_fill)
    _adapt_target()
    var urgent: int = int(URGENT_FILL_S*SYNTH.SAMPLE_RATE)
    var fill: int = ring_frames-free
    var want: int = target_fill-fill
    var pushed: int = 0
    var blocks: int = 0
    var over_budget: bool = false
    var t_begin: int = Time.get_ticks_usec()
    while want-pushed > 0:
        var n: int = mini(BLOCK_FRAMES,want-pushed)
        if n < BLOCK_FRAMES and fill+pushed >= urgent:
            break       # wait for a whole block
        var t0: int = Time.get_ticks_usec()
        var buf: PackedVector2Array = synth.render(n)
        var t1: int = Time.get_ticks_usec()
        pb.push_buffer(buf)
        perf.record_block(n,t1-t0)
        pushed += n
        blocks += 1
        if t1-t_begin > _budget_us and fill+pushed >= urgent:
            over_budget = true
            break
    perf.end_refill(free-pushed,ring_frames,blocks,pushed,over_budget,Time.get_ticks_usec()-t_begin)

## An underrun means the main thread was away longer than the ring lasts:
## queue more. After CALM_S seconds without one, shrink back (never below the
## pre-0.1.63 fill, so latency never gets worse than it was).
func _adapt_target() -> void:
    var now: int = Time.get_ticks_usec()
    if perf.underruns > _underruns_handled:
        _underruns_handled = perf.underruns
        _clean_since_us = now
        var grown: int = mini(ring_frames-BLOCK_FRAMES,int(float(target_fill)*GROWTH))
        if grown > target_fill:
            target_fill = grown
            perf.note_growth()
    elif target_fill > base_fill and float(now-_clean_since_us)/1000000.0 > CALM_S:
        target_fill = maxi(base_fill,int(float(target_fill)*0.9))
        _clean_since_us = now

# ------------------------------------------------------------- driving input

## The one tyre-slip rule (0..1): drives the squeal here and is what the tyre
## marks should follow, so sound and marks agree. Pure function of the inputs
## race.gd already passes to drive_tick(); it changes no physics.
static func tyre_slip_from(speed_kmh: float, drift_angle_deg: float, handbrake: float) -> float:
    var slip: float = clampf((absf(drift_angle_deg)-SLIP_ANGLE_START_DEG)/SLIP_ANGLE_SPAN_DEG,0.0,1.0)
    if handbrake > 0.45 and speed_kmh > 10.0:
        slip = maxf(slip,0.6)
    return slip

## True while the tyres slip at least `threshold` (default: where marks start).
func is_tyre_slipping(threshold: float = SLIP_MARK_THRESHOLD) -> bool:
    return _tyre_slip >= threshold

func drive_tick(speed_kmh: float,drift_angle_deg: float,gas: float,
        handbrake: float,_offroad: bool,dt: float) -> void:
    if dt <= 0.0 or synth == null:
        return
    if (synth_muted or audio_paused) and synth_player != null:
        synth_muted = false
        audio_paused = false
        synth_player.stream_paused = false
    var slip: float = tyre_slip_from(speed_kmh,drift_angle_deg,handbrake)
    _tyre_slip = slip
    synth.set_state(speed_kmh,gas,slip,dt)

## Engine start-up phase from the race (NitroEngineStart.Phase and its progress 0..1). Before RUNNING the
## engine / exhaust / turbo follow the start sequence; tyres and impacts are unaffected.
func set_engine_start(phase: int, progress: float) -> void:
    if synth != null:
        synth.set_engine_phase(phase,progress)

func wall_event(impact_mps: float) -> void:
    if synth != null:
        synth.impact(clampf(impact_mps/14.0,0.15,1.0))

## Continuous body-on-wall contact (sliding speed along the barrier, m/s);
## 0 when the car is clear of the walls. Drives the synth scrape layer.
func wall_contact(slide_mps: float) -> void:
    if synth != null:
        synth.scrape_target = clampf((slide_mps-1.0)/22.0,0.0,1.0) if slide_mps > 1.0 else 0.0

## Pause menu: freeze the sound exactly where it is (engine state, revs,
## pipe ringing all kept) and continue seamlessly on resume.
func pause_audio(on: bool) -> void:
    audio_paused = on
    if synth_player != null:
        synth_player.stream_paused = on or synth_muted

## Restart: back to a quiet idle with no transient carried over.
func reset() -> void:
    synth_muted = false
    audio_paused = false
    _tyre_slip = 0.0
    if synth_player != null:
        synth_player.stream_paused = false
    if synth != null:
        synth.reset_state()

func silence() -> void:
    synth_muted = true
    _tyre_slip = 0.0
    if synth_player != null:
        # clear_buffer() is illegal while playing; pausing keeps it silent.
        synth_player.stream_paused = true
    if synth != null:
        synth.rpm = synth.idle_rpm
        synth.squeal = 0.0
        synth.scrape = 0.0
        synth.scrape_target = 0.0

# ----------------------------------------------------------------- diagnostics

## Whole perf snapshot as text (probes, logs).
func perf_report() -> String:
    return perf.report() if perf != null else ""

## Diagnostics (DEVELOPER > AUDIO DEBUG OVERLAY): live synth state, lifecycle
## and the audio performance counters.
func debug_lines() -> PackedStringArray:
    var out: PackedStringArray = []
    if synth == null:
        return out
    out.append("ENGINE %s  •  %d cyl  •  %d exhaust bank(s)" % [synth.layout,synth.cylinders,synth._banks])
    out.append("RPM %4d  gear %d  load %.2f  firing %.0f Hz%s" % [int(synth.rpm),synth.gear,synth.load,
        synth.firing_hz(),"  LIMITER" if synth.on_limiter() else ""])
    out.append("afterfire %.2f  misfires %d  shifts %d  limiter hits %d" % [synth.afterfire,synth.misfires,
        synth.shifts,synth.limiter_hits])
    out.append("TYRES squeal %.2f  slip %.2f%s   WALL scrape %.2f" % [synth.squeal,_tyre_slip,
        " (MARKS)" if is_tyre_slipping() else "",synth.scrape])
    out.append("MIX engine %d%%  tyres %d%%  effects %d%%%s" % [int(synth.engine_gain*100.0),
        int(synth.tyre_gain*100.0),int(synth.fx_gain*100.0),"  (MUTED)" if synth_muted else ("  (PAUSED)" if audio_paused else "")])
    if state == State.ACTIVE:
        out.append("LIFECYCLE ACTIVE  started %.1f s after creation  fade %d%%  block %d frames" % [
            activation_delay_s,int(_fade_t*100.0),BLOCK_FRAMES])
    else:
        out.append("!LIFECYCLE SILENT (configured, waiting for activate()%s)" % ["; auto-start when terrain ready" if auto_activate else ""])
        return out
    out.append_array(perf.lines(PERF.render_stats()))
    return out
