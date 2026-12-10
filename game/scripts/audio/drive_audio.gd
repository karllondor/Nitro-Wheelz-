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

const Comparison = preload("res://scripts/audio/engine_comparison.gd")
const Spatial = preload("res://scripts/audio/spatial_audio.gd")
## SPATIAL AUDIO 3.0 (developer choice, kept for the session, race and Replay Studio). LEGACY is the untouched
## stereo mix; SPATIAL renders the same synth with stems into positional emitters (spatial_audio.gd).
enum Output { LEGACY, SPATIAL }
static var preferred_output := Output.LEGACY
var output := Output.LEGACY
var spatial: Spatial          # created on the first SPATIAL request: a LEGACY race keeps its single player
var _spatial_target: Node3D
var _spatial_key := ""
## LEGACY <-> SPATIAL crossfade, in the samples (not in player volumes: a 3D player applies its volume a frame or
## two later than a 2D one, which left a hole). The new path starts with as much silence as the old path still has
## queued, so block k lands at the same moment in both rings; the gains ramp per sample over Spatial.FADE_S.
enum Xfade { NONE, TO_SPATIAL, TO_LEGACY }
var _xf := Xfade.NONE
var _xf_pos := 0             # frames of the new path rendered since the switch
var _xf_drain := 0.0         # s until the old path has played out its last (faded) block
## A 3D player starts its playback at the next physics tick, a 2D one at once. LEGACY -> SPATIAL therefore waits
## ("arming") until the emitters really consume, then aligns the rings and starts the crossfade.
var _arming := false
var _arming_s := 0.0
const ARMING_MAX_S := 0.25
var comparison: Comparison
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

func _ready() -> void:
    _created_us = Time.get_ticks_usec()
    synth = SYNTH.new()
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
    output = Output.LEGACY
    _xf = Xfade.NONE
    _arming = false
    if _wants_spatial():
        _enter_spatial(false)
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
    if spatial != null:
        spatial.stop()
    output = Output.LEGACY
    _xf = Xfade.NONE
    _arming = false
    _set_stems(false)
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

func _process(delta: float) -> void:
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
    _follow_output()
    if _fade_t < 1.0:
        _fade_t = minf(1.0,_fade_t+perf.frame_ms_last/1000.0/FADE_IN_S) if perf.frame_ms_last > 0.0 else _fade_t
        if output == Output.LEGACY:
            synth_player.volume_db = lerpf(SILENT_DB,VOLUME_DB,_fade_t*_fade_t)
    if _arming:
        _arming_s += maxf(delta,0.0)
        if spatial.started() or _arming_s >= ARMING_MAX_S:
            _armed()
    if _xf != Xfade.NONE and _xf_pos >= _xfade_frames():
        _xf_drain -= maxf(delta,0.0)
        if _xf_drain <= 0.0:
            _end_xfade()
    _refill()
    if _log_perf:
        perf.log_line()

## Keep the generator ring at its target fill, in whole BLOCK_FRAMES blocks,
## inside a time budget. A partial block is only rendered when the ring is
## close to empty.
func _refill() -> void:
    var spatial_on := output == Output.SPATIAL and spatial != null and spatial.lead_playback() != null
    var pb: AudioStreamGeneratorPlayback = spatial.lead_playback() if spatial_on else synth_playback
    if pb == null:
        return
    var xf_len := _xfade_frames()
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
        var buf: PackedVector2Array = comparison.render(n) if comparison != null else synth.render(n)
        var stems: PackedFloat32Array = comparison.last_stems if comparison != null else synth.stems
        var active: int = comparison.last_stem_active if comparison != null else synth.stem_active
        # Crossfade gains of this block for the new path (g0 -> g1); the old path gets the complement.
        var g0 := 1.0
        var g1 := 1.0
        if _xf != Xfade.NONE:
            g0 = clampf(float(_xf_pos)/xf_len,0.0,1.0)
            g1 = clampf(float(_xf_pos+n)/xf_len,0.0,1.0)
            _xf_pos += n
        var n0 := _xf_new(g0)
        var n1 := _xf_new(g1)
        var o0 := _xf_new(1.0-g0)
        var o1 := _xf_new(1.0-g1)
        if spatial_on:
            # One synthesis: the same block's layers go to the six emitters.
            spatial.push(stems,n,active,n0,n1)
            if _xf == Xfade.TO_SPATIAL and g0 < 1.0:
                synth_playback.push_buffer(_ramp(buf,o0,o1))
        else:
            pb.push_buffer(_ramp(buf,n0,n1) if g0 < 1.0 else buf)
            if _xf == Xfade.TO_LEGACY and g0 < 1.0:
                spatial.push(stems,n,active,o0,o1)
        var t1: int = Time.get_ticks_usec()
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
        if spatial != null:
            spatial.pause(false)
    var slip: float = tyre_slip_from(speed_kmh,drift_angle_deg,handbrake)
    _tyre_slip = slip
    if spatial != null:
        # Approximation (no per-wheel telemetry): a drift is the rear tyres sliding; a straight-line skid or
        # wheelspin is shared, still rear-biased on these RWD cars.
        spatial.set_tyre_split(lerpf(0.62,0.92,clampf(absf(drift_angle_deg)/30.0,0.0,1.0)))
    synth.set_state(speed_kmh,gas,slip,dt)
    if comparison != null:
        comparison.tick(speed_kmh, gas, slip, dt)

func wall_event(impact_mps: float) -> void:
    if synth != null:
        var strength := clampf(impact_mps/14.0,0.15,1.0)
        synth.impact(strength)
        if comparison != null:
            comparison.impact(strength)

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
    if spatial != null:
        spatial.pause(on or synth_muted)

## Restart: back to a quiet idle with no transient carried over.
func reset() -> void:
    synth_muted = false
    audio_paused = false
    _tyre_slip = 0.0
    if synth_player != null:
        synth_player.stream_paused = false
    if spatial != null:
        spatial.pause(false)
    if synth != null:
        synth.reset_state()
        if comparison != null:
            comparison.reset()

func silence() -> void:
    synth_muted = true
    _tyre_slip = 0.0
    if synth_player != null:
        # clear_buffer() is illegal while playing; pausing keeps it silent.
        synth_player.stream_paused = true
    if spatial != null:
        spatial.pause(true)
    if synth != null:
        synth.rpm = synth.idle_rpm
        synth.squeal = 0.0
        synth.scrape = 0.0
        synth.scrape_target = 0.0

# ---------------------------------------------------------------- spatial 3.0

## The car node the emitters follow and its profile key (audio_emitters.json). Again on a car swap.
func set_spatial_target(node: Node3D, profile_key: String) -> void:
    _spatial_target = node
    _spatial_key = profile_key
    if spatial != null:
        spatial.set_target(node,profile_key)
    _follow_output()

## Body contact for the collision emitter: direction from the car towards the wall it touches (world space).
func set_contact_normal(toward_wall_world: Vector3) -> void:
    if spatial != null:
        spatial.set_contact(toward_wall_world)

func set_output(mode: int) -> void:
    preferred_output = mode
    _follow_output()

func spatial_supported() -> bool:
    if not is_instance_valid(_spatial_target):
        return false
    return comparison.supports_stems() if comparison != null else synth.supports_stems()

func _wants_spatial() -> bool:
    return preferred_output == Output.SPATIAL and spatial_supported()

## Switch only when the choice or the voice's support changed. Never restarts the synth: the next block is
## rendered with (or without) stems from the same state.
func _follow_output() -> void:
    if state != State.ACTIVE:
        return
    var want := _wants_spatial()
    if want and output == Output.LEGACY and not _arming:
        _enter_spatial(true)
    elif not want and _arming:
        _arming = false
        spatial.stop()
        _set_stems(false)
    elif not want and output == Output.SPATIAL:
        _enter_legacy()

func _set_stems(on: bool) -> void:
    if comparison != null:
        comparison.set_stem_mode(on)
    elif synth != null:
        synth.stem_mode = on

func _enter_spatial(crossfade: bool) -> void:
    if spatial == null:
        spatial = Spatial.new()
        add_child(spatial)
        spatial.set_target(_spatial_target,_spatial_key)
    _end_xfade()
    _set_stems(true)
    var fading := crossfade and synth_player.playing and not synth_player.stream_paused
    # A crossfade starts at full volume (the samples carry the fade); otherwise a short fade in from silence.
    spatial.start(0,fading)
    spatial.pause(audio_paused or synth_muted)
    if fading:
        # The stereo player stays the output until the emitters consume (_armed).
        _arming = true
        _arming_s = 0.0
        return
    output = Output.SPATIAL
    perf.rebase_skips(spatial.lead_playback().get_skips())
    synth_player.stop()

## The emitters consume: queue as much silence as the stereo player still holds (same sample, same moment in
## both paths), then crossfade.
func _armed() -> void:
    _arming = false
    var held: int = ring_frames-synth_playback.get_frames_available()
    spatial.push_silence(maxi(0,held-spatial.queued_frames()))
    output = Output.SPATIAL
    perf.rebase_skips(spatial.lead_playback().get_skips())
    _begin_xfade(Xfade.TO_SPATIAL,held)

func _enter_legacy() -> void:
    _end_xfade()
    _arming = false
    output = Output.LEGACY
    var queued := 0
    var fading := spatial != null and spatial.running and not (audio_paused or synth_muted)
    if fading:
        queued = spatial.queued_frames()   # its layers stay on until the old path has played out
    else:
        if spatial != null:
            spatial.stop()
        _set_stems(false)
    synth_player.stop()
    synth_player.play()
    synth_player.stream_paused = audio_paused or synth_muted
    synth_playback = synth_player.get_stream_playback() as AudioStreamGeneratorPlayback
    if queued > 0:
        var lead := PackedVector2Array()
        lead.resize(queued)
        synth_playback.push_buffer(lead)
    perf.rebase_skips(synth_playback.get_skips())
    if fading:
        synth_player.volume_db = VOLUME_DB
        _fade_t = 1.0
        _begin_xfade(Xfade.TO_LEGACY,queued)
    else:
        _fade_t = 0.0
        synth_player.volume_db = SILENT_DB

## Crossfade gain at position x (the other path gets _xf_new(1 - x)). The two paths are the same engine but not
## the same waveform (3D panning, cone filters, the stereo path's room), and a 2D and a 3D generator can sit up to a
## resampler chunk apart: their correlation is between about 0 and 1. Normalised for 0.5, the sum stays within
## about +-1.8 dB of flat for any of those (linear: -3 dB at 0; equal power: +3 dB at 1).
static func _xf_new(x: float) -> float:
    return x/sqrt(x*x+(1.0-x)*(1.0-x)+x*(1.0-x))

func _xfade_frames() -> int:
    return maxi(1,int(Spatial.FADE_S*SYNTH.SAMPLE_RATE))

func _begin_xfade(dir: int, lead_frames: int) -> void:
    _xf = dir
    _xf_pos = 0
    # The old path's last faded block plays out after its own queue and the fade, plus one mix period.
    _xf_drain = float(lead_frames)/SYNTH.SAMPLE_RATE+0.1

## Finish a crossfade now: the old path stops (a new switch during a fade cuts the old tail short).
func _end_xfade() -> void:
    match _xf:
        Xfade.TO_SPATIAL:
            synth_player.stop()
        Xfade.TO_LEGACY:
            if spatial != null:
                spatial.stop()
            if output == Output.LEGACY:
                _set_stems(false)
    _xf = Xfade.NONE

static func _ramp(buf: PackedVector2Array, g0: float, g1: float) -> PackedVector2Array:
    var out := buf.duplicate()
    var n := out.size()
    var d := (g1-g0)/maxf(1.0,float(n))
    for i in n:
        out[i] *= g0+d*i
    return out

func output_label() -> String:
    if output == Output.SPATIAL:
        return "SPATIAL 3D  ·  " + spatial.status()
    if preferred_output == Output.SPATIAL:
        return "LEGACY MIX  ·  this voice has no separated layers" if is_instance_valid(_spatial_target) else "LEGACY MIX  ·  no car to follow"
    return "LEGACY MIX  ·  original stereo"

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
    out.append(output_label())
    out.append_array(perf.lines(PERF.render_stats()))
    return out
