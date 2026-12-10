extends RefCounted
## One audible renderer. The stock renderer supplies the acoustic reference,
## and an optional mechanics-only OPUS 2.1 instance supplies common dynamics.
const Stock = preload("res://scripts/audio/engine_synth.gd")
const OpusProfiles = preload("res://scripts/audio/variants/opus/profiles.gd")
const AstraProfiles = preload("res://scripts/audio/variants/astra/profiles.gd")
const Powertrain = preload("res://scripts/audio/variants/opus21/nitro_powertrain.gd")
const PowerParams = preload("res://scripts/audio/variants/opus21/opus21_params.gd")
const PowerProfiles = preload("res://scripts/audio/variants/opus21/profiles.gd")
const Tel = preload("res://scripts/audio/variants/opus21/opus21_telemetry.gd")
const VOICES := ["STOCK", "OPUS", "ASTRA", "OPUS21", "ASTRA21", "HYBRID", "OPUS_HYBRID"]
## Voices with their own continuous start (drive_start): the live race start, STARTUP and the shared DYNAMICS start.
const LIVE_START := ["HYBRID", "OPUS_HYBRID"]
const LABELS := {"STOCK":"STOCK", "OPUS":"OPUS 2.0", "ASTRA":"ASTRA 2.0", "OPUS21":"OPUS 2.1", "ASTRA21":"ASTRA 2.1", "HYBRID":"NITRO HYBRID", "OPUS_HYBRID":"OPUS HYBRID"}
## Engine System 2.1 generators: each brings its own adapter (create / drive / trace_row / telemetry_from_row,
## see variants/opus21/opus21_adapter.gd). An adapter that is not in this build leaves its button disabled.
const ADAPTERS := {
    "OPUS21": "res://scripts/audio/variants/opus21/opus21_adapter.gd",
    "ASTRA21": "res://scripts/audio/variants/astra21/astra21_adapter.gd",
}
## ACOUSTIC: every voice gets the QA synth's revs / load / gear / cut (the 2.0 comparison).
## DYNAMICS shares an OPUS 2.1 powertrain across all voices by default.
## Native selection lets either 2.1 voice use its own event/shaft clock again.
enum Mode { ACOUSTIC, DYNAMICS }
const RATE := 22050
const RAMP := 330 # 15 ms out, then 15 ms in, in the same generator
const MAX_TICKS := 960 # eight seconds at the race physics rate (120 Hz)
const MAX_FRAMES := 8 * RATE
const START_FRAMES := RATE * 2
enum Source { LIVE, TRACE, STARTUP }
enum Field { FRAMES, SPEED, THROTTLE, SLIP, RPM, TARGET_RPM, LOAD, GEAR, AFTERFIRE, BOOST, CUT_SECONDS, SQUEAL, SCRAPE,
    TEL_V_FWD, TEL_SPEED, TEL_GAS, TEL_BRAKE, TEL_HANDBRAKE, TEL_REAR_TRACTION, TEL_REAR_LAT_USE, TEL_SLIDING, TEL_OFFROAD,
    TEL_VALID }   # TEL_*: appended in 2.1 (older 13-field rows replay as before)

signal audition_changed(voice: String, mode: int)
signal changed
var stock: Stock
var profile: Dictionary
var car_key: String
var selected := "STOCK"
var source := Source.LIVE
var mode := Mode.ACOUSTIC
var native_dynamics := false
var full_range_acoustics := true
var _shared: Powertrain
var _shared_synced := false
var _shared_active := false
var _shared_control := Vector3.ZERO
var game_gear := 0
var _trace_game_gear := 0
var _audible := Vector3.ZERO
var _clutch := -1.0
var _shift := false
var _limiter := false
var _provider := "STOCK RPM map"
var _trims := {"STOCK":0.0, "OPUS":0.0, "ASTRA":0.0, "OPUS21":0.0, "ASTRA21":0.0, "HYBRID":0.0, "OPUS_HYBRID":0.0}
var trim_db: float:
    get: return _trims[selected]
var recording := false
var trace: Array[PackedFloat64Array] = []
var _trace_frames := 0.0
var _voice
var _next_voice
var _scripts := {}
var _playing := "STOCK"
var _source := Source.LIVE
var _index := 0
var _clip_pcm := PackedVector2Array()
var _remaining := 0
var _position := 0
var _pending := false
var _gain := 1.0
var _trim_gain := 1.0
var _current_adapter: GDScript
var _telemetry := PackedFloat32Array()
var _start_seconds := -1.0
var _live_start_known := false
var _adapters := {}
## SPATIAL AUDIO 3.0: with stem_mode on, render() also returns the active voice's layers in last_stems
## (frames * 5, see engine_voice.gd), with the same selection ramp and trim as the stereo block.
var stem_mode := false
var last_stems := PackedFloat32Array()
var last_stem_active := 0
var _clip_stems := PackedFloat32Array()

func _init(driver: Stock, settings: Dictionary, key: String) -> void:
    stock = driver
    _voice = stock
    profile = settings.duplicate(true)
    car_key = key

## Variant scripts are loaded when first selected.
static func available(id: String) -> bool:
    return id in VOICES and (not ADAPTERS.has(id) or ResourceLoader.exists(ADAPTERS[id]))

func set_stem_mode(on: bool) -> void:
    stem_mode = on
    for v in [stock, _voice, _next_voice]:
        if v != null:
            v.stem_mode = on

## The voice now audible really separates its layers (STOCK, NITRO HYBRID, OPUS 2.0, OPUS HYBRID).
func supports_stems() -> bool:
    var v = _next_voice if _pending and _next_voice != null else _voice
    return v != null and v.supports_stems()

func _adapter(id: String):
    if not _adapters.has(id) and ADAPTERS.has(id) and available(id):
        _adapters[id] = load(ADAPTERS[id])
    return _adapters.get(id)

func _new_voice(id: String):
    if id == "HYBRID":
        if not _scripts.has(id):
            _scripts[id] = load("res://scripts/audio/variants/hybrid/nitro_hybrid.gd")
        var hybrid = _scripts[id].new()
        hybrid.configure(profile,car_key)
        return hybrid
    if id == "OPUS_HYBRID":
        if not _scripts.has(id):
            _scripts[id] = load("res://scripts/audio/variants/opus_hybrid/opus_hybrid.gd")
        var opus_hybrid = _scripts[id].new()
        opus_hybrid.configure(profile,car_key)
        return opus_hybrid
    var adapter = _adapter(id)
    if adapter != null:
        var v = adapter.create(profile, car_key)
        v.full_range_acoustics = full_range_acoustics
        return v
    var voice
    var patches := {}
    # Resolve the optional DSP on selection, before the mixer requests a block.
    # Keep its script for this race so repeat switches reuse the compiled code.
    if id != "STOCK" and not _scripts.has(id):
        var path := "res://scripts/audio/variants/opus/engine_synth.gd" if id == "OPUS" else "res://scripts/audio/variants/astra/astra_engine_synth.gd"
        _scripts[id] = load(path)
    match id:
        "OPUS":
            voice = _scripts[id].new()
            patches = OpusProfiles.PATCHES
        "ASTRA":
            voice = _scripts[id].new()
            patches = AstraProfiles.PATCHES
        _:
            voice = Stock.new()
    var settings := profile.duplicate()
    var patch: Dictionary = patches.get(car_key, {})
    for key in patch:
        if patch[key] == null:
            settings.erase(key)
        else:
            settings[key] = patch[key]
    voice.apply_profile(settings)
    if id != "STOCK":
        voice.full_range_acoustics = full_range_acoustics
    return voice

func select(id: String) -> void:
    if id in VOICES and id != selected and available(id):
        selected = id
        _request()

func listen(mode: Source) -> void:
    if mode == Source.TRACE and (trace.is_empty() or recording):
        return
    if source == mode and mode == Source.LIVE:
        return
    source = mode
    _request()

func _prepare() -> void:
    # An inactive renderer can still contain an old wall impact or exhaust tail.
    # Only reuse a live voice that is currently advancing on the sample clock.
    if source == Source.LIVE and _source == Source.LIVE and selected == _playing and selected != "STOCK":
        _next_voice = _voice
    else:
        _next_voice = _new_voice(selected)
    _next_voice.stem_mode = stem_mode

func _request() -> void:
    _prepare()
    _pending = true
    changed.emit()

func record(on: bool) -> void:
    if on:
        listen(Source.LIVE)
        trace.clear()
        _trace_frames = 0
    recording = on
    changed.emit()

## The drive model's telemetry of this physics tick (race.gd, before drive_tick; see opus21_telemetry.gd).
func track_throttle(raw_pedal: float, delta: float) -> void:
    _live_start_known = true
    if _start_seconds >= 0.0 or raw_pedal > 0.05:
        _start_seconds = maxf(_start_seconds, 0.0) + delta

func needs_telemetry() -> bool:
    return recording or mode == Mode.DYNAMICS or ADAPTERS.has(_playing) or ADAPTERS.has(selected)

func set_game_gear(gear: int) -> void:
    game_gear = gear

func telemetry(frame: PackedFloat32Array, gear: int, cut: bool) -> void:
    var timing := _startup_timing(_start_seconds)
    game_gear = gear
    frame.append(gear)
    frame.append(float(cut))
    frame.append(timing.x)
    frame.append(timing.y)
    _telemetry = frame

static func _startup_timing(seconds: float) -> Vector2:
    var phase := 0 if seconds < 0.0 else (1 if seconds < 0.60 else (2 if seconds < 0.95 else 3))
    var progress := clampf(seconds / 0.60 if phase == 1 else (seconds - 0.60) / 0.35,0.0,1.0)
    return Vector2(phase,progress)

func _live_startup() -> Vector2:
    return _startup_timing(_start_seconds) if _live_start_known else Vector2(3,1)

static func _recorded_startup(tel: PackedFloat32Array) -> Vector2:
    return Vector2(tel[Tel.SIZE+2],tel[Tel.SIZE+3]) if tel.size() >= Tel.SIZE+4 else Vector2(3,1)

func set_mode(value: int) -> void:
    if value == mode:
        return
    mode = value
    _shared_active = false
    _shared_synced = false
    if selected == "STOCK" or source != Source.LIVE:
        _request()
    else:
        changed.emit()

func set_native(on: bool) -> void:
    if native_dynamics == on:
        return
    native_dynamics = on
    if source == Source.TRACE:
        _request()
    changed.emit()

func _uses_shared() -> bool:
    return mode == Mode.DYNAMICS and (not native_dynamics or _current_adapter == null)

func _make_shared() -> void:
    if _shared != null:
        return
    _shared = Powertrain.new()
    var settings := PowerProfiles.settings_for(profile, car_key)
    _shared.configure(PowerParams.build(settings,PowerParams.car_json(car_key),PowerProfiles.POWERTRAIN.get(car_key,{})))

func _step_shared(tel: PackedFloat32Array, speed: float, gas: float, slip: float, dt: float,
        startup: Vector2) -> void:
    _make_shared()
    var frame := tel if tel.size() >= Tel.SIZE and tel[Tel.VALID] > 0.0 else Tel.degraded(speed,gas,slip)
    if not _shared_synced:
        if startup.x < Powertrain.Phase.RUN:
            _shared.reset(Powertrain.Phase.OFF)
        else:
            _shared.sync_to_road(frame[Tel.V_FWD],frame[Tel.GAS])
        _shared_synced = true
    if startup.x != Powertrain.Phase.RUN or _shared.phase != Powertrain.Phase.RUN:
        _shared.set_phase(int(startup.x),startup.y)
    _shared.step(frame,dt)
    # The downstream acoustic clocks need the operating point, not a second
    # voice's combustion waveform or an ever-growing event history.
    while _shared.queued() > 0:
        _shared.pop_firing()
    _shared_active = true

func _copy_shared() -> void:
    _voice.rpm = _shared.rpm_audio()
    _voice.target_rpm = _voice.rpm
    _voice.load = _shared.load_acoustic()
    _voice.gear = _shared.gear
    _voice.boost = _shared.boost()
    _voice._cut_timer = 0.001 if _shared.cut_fraction() > 0.28 or (_shared.shifting() and _shared.clutch_e < 0.30) else 0.0
    _voice.shifts = _shared.shifts
    _voice.limiter_hits = _shared.limiter_cuts

func tick(speed: float, gas: float, slip: float, dt: float) -> void:
    if recording:
        var frames := roundi(_trace_frames + RATE * dt) - roundi(_trace_frames)
        _trace_frames += RATE * dt
        var row := PackedFloat64Array([frames, speed, gas, slip, stock.rpm, stock.target_rpm,
                stock.load, stock.gear, stock.afterfire, stock.boost, stock._cut_timer, stock.squeal, stock.scrape_target])
        var at := row.size()
        row.resize(at + _telemetry.size())
        for index in _telemetry.size():
            row[at + index] = _telemetry[index]
        trace.append(row)
        if trace.size() >= MAX_TICKS or roundi(_trace_frames) >= MAX_FRAMES:
            record(false)
    _shared_control = Vector3(speed,gas,slip)
    if _source == Source.LIVE and _voice != stock and not (_pending and selected == "STOCK" and mode == Mode.ACOUSTIC):
        _drive_voice(_telemetry,speed,gas,slip,dt,_live_startup())

func _drive_voice(tel: PackedFloat32Array, speed: float, gas: float, slip: float, dt: float,
        startup := Vector2(3,1)) -> void:
    # A change with no elapsed play time seeds the renderer from the current
    # operating point but leaves the provider's integration clock untouched.
    var adapter := _current_adapter
    var shared := _uses_shared()
    if adapter != null:
        adapter.drive(_voice,mode == Mode.DYNAMICS and not shared,tel,speed,gas,slip,dt)
    else:
        _voice.set_state(speed,gas,slip,dt)
    if shared:
        _step_shared(tel,speed,gas,slip,dt,startup if _playing in LIVE_START else Vector2(3,1))
        _copy_shared()
    elif mode == Mode.ACOUSTIC and _source != Source.STARTUP:
        _copy_drive_state()
    else:
        _shared_active = false
        _shared_synced = false
    if _playing in LIVE_START:
        _voice.drive_start(int(startup.x),startup.y,dt,shared,not shared or _shared._caught)

func _copy_drive_state() -> void:
    _voice.rpm = stock.rpm
    _voice.target_rpm = stock.target_rpm
    _voice.gear = stock.gear
    _voice.load = stock.load
    _voice._prev_gas = stock._prev_gas
    _voice._cut_timer = stock._cut_timer
    _voice.boost = stock.boost
    _voice.afterfire = stock.afterfire
    _voice.squeal = stock.squeal
    _voice.scrape_target = stock.scrape_target

func impact(strength: float) -> void:
    if _source == Source.LIVE and _voice != stock:
        _voice.impact(strength)

func reset() -> void:
    _start_seconds = -1.0
    _telemetry.clear()
    _shared = null
    _shared_synced = false
    _shared_active = false
    _shared_control = Vector3.ZERO
    game_gear = 0
    record(false)
    trace.clear()
    source = Source.LIVE
    _next_voice = stock if selected == "STOCK" and mode == Mode.ACOUSTIC else _new_voice(selected)
    _next_voice.stem_mode = stem_mode
    _commit_source()
    _gain = 0.0
    changed.emit()

func set_trim(db: float) -> void:
    _trims[selected] = clampf(db, -18, 0)

func _commit_source() -> void:
    var source_changed := _source != source
    _source = source
    _playing = selected
    _current_adapter = _adapters.get(_playing)
    _pending = false
    _index = 0
    _position = 0
    _clip_pcm.clear()
    _clip_stems.clear()
    _remaining = 0
    _voice = _next_voice
    _next_voice = null
    _trim_gain = db_to_linear(_trims[_playing])
    if _source != Source.LIVE or source_changed:
        _shared = null
        _shared_synced = false
        _shared_active = false
    if _source == Source.LIVE and _uses_shared() and _voice != stock:
        _drive_voice(_telemetry,_shared_control.x,_shared_control.y,_shared_control.z,0.0,_live_startup())
    if _source == Source.LIVE and _voice != stock and mode == Mode.ACOUSTIC:
        _copy_drive_state()
        if _playing in LIVE_START:
            var startup := _live_startup()
            _voice.drive_start(int(startup.x),startup.y,0.0,false,true)
    audition_changed.emit(_playing, _source)

func active_variant() -> String:
    return _playing

func _trace_tick() -> void:
    var row := trace[_index]
    _remaining = maxi(1, roundi(row[Field.FRAMES]))
    _trace_game_gear = int(row[Field.TEL_VALID+1]) if row.size() > Field.TEL_VALID+1 else 0
    var adapter := _current_adapter
    if mode == Mode.DYNAMICS:
        var tel := _trace_telemetry(row)
        if adapter != null and not _uses_shared():
            tel = adapter.telemetry_from_row(row, Field.TEL_V_FWD)
        _drive_voice(tel,row[Field.SPEED],row[Field.THROTTLE],row[Field.SLIP],float(_remaining)/RATE,
            _recorded_startup(tel))
        _index += 1
        return
    if adapter != null:
        var frame: PackedFloat32Array = adapter.telemetry_from_row(row, Field.TEL_V_FWD)
        adapter.drive(_voice, false, frame, row[Field.SPEED], row[Field.THROTTLE], row[Field.SLIP], float(_remaining) / RATE)
    else:
        _voice.set_state(row[Field.SPEED], row[Field.THROTTLE], row[Field.SLIP], float(_remaining) / RATE)
    _voice.rpm = row[Field.RPM]
    _voice.target_rpm = row[Field.TARGET_RPM]
    _voice.load = row[Field.LOAD]
    _voice.gear = int(row[Field.GEAR])
    _voice.afterfire = row[Field.AFTERFIRE]
    _voice.boost = row[Field.BOOST]
    _voice._cut_timer = row[Field.CUT_SECONDS]
    _voice.squeal = row[Field.SQUEAL]
    _voice.scrape_target = row[Field.SCRAPE]
    if _playing in LIVE_START:
        var startup := _recorded_startup(_trace_telemetry(row))
        _voice.drive_start(int(startup.x),startup.y,float(_remaining)/RATE,false,true)
    _index += 1

func _trace_telemetry(row: PackedFloat64Array) -> PackedFloat32Array:
    if row.size() <= Field.TEL_VALID:
        return PackedFloat32Array()
    return PackedFloat32Array(Array(row.slice(Field.TEL_V_FWD)))

func _capture_audible() -> void:
    _audible = Vector3(_voice.rpm,_voice.gear,_voice.load)
    _clutch = -1.0
    _shift = false
    _limiter = _voice.on_limiter()
    _provider = "STOCK RPM map"
    if mode == Mode.DYNAMICS and _source != Source.STARTUP:
        if _shared_active and _uses_shared():
            _provider = "OPUS 2.1 · COMMON"
            _clutch = _shared.clutch_e
            _shift = _shared.shifting()
            _limiter = _shared.on_limiter()
        elif _playing == "OPUS21" and _voice.dynamics:
            _provider = "OPUS 2.1 · NATIVE"
            _clutch = _voice.pt.clutch_e
            _shift = _voice.pt.shifting()
        elif _playing == "ASTRA21" and _voice.dynamics:
            _provider = "ASTRA 2.1 · NATIVE"
            _clutch = _voice.motor.drive.clutch
            _shift = _voice.motor.drive.shift_left > 0.0
            _limiter = _voice.motor.cutting
    if _source == Source.STARTUP:
        _provider = "STARTUP · " + LABELS[_playing]

func audio_gear() -> int:
    return int(_audible.y) if _audible.y > 0.0 else stock.gear

func diagnostics() -> String:
    var physical := game_gear if _source == Source.LIVE else (_trace_game_gear if _source == Source.TRACE else 0)
    var game := str(physical) if physical > 0 else "—"
    var clutch := "%d%%" % roundi(_clutch*100.0) if _clutch >= 0 else "—"
    return "ACTIVE ENGINE  %s
RPM  %d   LOAD  %d%%
GEAR  AUDIO %d / GAME %s
ACTIVE DYNAMICS PROVIDER  %s
CLUTCH  %s   SHIFT  %s   LIMITER  %s" % [
        LABELS[_playing],roundi(_audible.x),roundi(_audible.z*100),audio_gear(),game,_provider,
        clutch,"ON" if _shift else "—","ON" if _limiter else "—"]

func _start_tick() -> void:
    var sec := float(_position) / RATE
    var phase := 1 if sec < 0.60 else (2 if sec < 0.95 else 3)
    var progress := sec / 0.60 if phase == 1 else clampf((sec - 0.60) / 0.35, 0, 1)
    _remaining = mini(368, START_FRAMES - _position)
    if _playing in LIVE_START:
        if phase < 3:
            var boundary := ceili((0.60 if phase == 1 else 0.95) * RATE)
            _remaining = mini(_remaining,boundary-_position)
        # The isolated preview has its own powertrain. The live controls
        # are read again when the normal selection ramp returns to the race.
        _voice.rpm = _voice.idle_rpm
        _drive_voice(PackedFloat32Array(),0.0,0.0,0.0,float(_remaining)/RATE,Vector2(phase,progress))
        return
    if _playing != "STOCK":
        _voice.set_engine_phase(phase, progress)
    var adapter := _current_adapter
    if adapter != null:
        adapter.drive(_voice, mode == Mode.DYNAMICS, PackedFloat32Array(), 0.0, 0.0, 0.0, float(_remaining) / RATE)
    else:
        _voice.set_state(0.0, 0.0, 0.0, float(_remaining) / RATE)

func render(frames: int) -> PackedVector2Array:
    if _voice == stock and not _pending and _gain == 1.0 and _trim_gain == 1.0 and _trims["STOCK"] == 0.0:
        _capture_audible()
        var fast := stock.render(frames)
        if stem_mode:
            last_stems = _stems_of(stock, frames)
            last_stem_active = stock.stem_active
        return fast
    var out := PackedVector2Array()
    var out_st := PackedFloat32Array()
    last_stem_active = 0
    while out.size() < frames:
        if _pending and _gain <= 0.0:
            _commit_source()
        _voice.engine_gain = stock.engine_gain
        _voice.tyre_gain = stock.tyre_gain if _source != Source.STARTUP else 0.0
        _voice.fx_gain = stock.fx_gain if _source != Source.STARTUP else 0.0
        if _remaining == 0 and _source != Source.LIVE:
            if _source == Source.TRACE and _index < trace.size():
                _trace_tick()
            elif _source == Source.STARTUP and _position < START_FRAMES:
                _start_tick()
            else:
                # End the clip on a release envelope before returning to the run.
                if not _pending:
                    listen(Source.LIVE)
                _remaining = RAMP
            # A recorded physics tick always renders in one block. Partial mixer
            # refills and rapid switching cannot alter the DSP modulation clock.
            _clip_pcm = _voice.render(_remaining)
            if stem_mode:
                _clip_stems = _stems_of(_voice, _remaining)
                last_stem_active |= _voice.stem_active
        var count := frames - out.size()
        if _source != Source.LIVE:
            count = mini(count, _remaining)
        if _pending:
            count = mini(count, maxi(1, ceili(_gain * RAMP)))
        var block: PackedVector2Array
        var st := PackedFloat32Array()
        if _source == Source.LIVE:
            block = _voice.render(count)
            if stem_mode:
                st = _stems_of(_voice, count)
                last_stem_active |= _voice.stem_active
        else:
            var offset := _clip_pcm.size() - _remaining
            block = _clip_pcm.slice(offset, offset + count)
            if stem_mode:
                st = _clip_stems.slice(offset*5, (offset + count)*5)
        var trim := db_to_linear(_trims[_playing])
        var target := 0.0 if _pending else 1.0
        var stock_start := _source == Source.STARTUP and _playing == "STOCK" and _position < RATE * 0.35
        if _gain != target or _trim_gain != 1.0 or trim != 1.0 or stock_start:
            for i in count:
                _gain = move_toward(_gain, target, 1.0 / RAMP)
                _trim_gain = move_toward(_trim_gain, trim, 1.0 / RAMP)
                var gain := _gain * _trim_gain
                if stock_start:
                    # QA activates a running idle with the drive player's -60 to -8 dB fade.
                    var t := minf(1.0, float(_position + i) / (RATE * 0.35))
                    gain *= db_to_linear(lerpf(-52.0, 0.0, t*t))
                block[i] *= gain
                if stem_mode:
                    for k in 5:
                        st[i*5+k] *= gain
        if _source != Source.LIVE:
            _remaining -= count
            _position += count
        _capture_audible()
        if count == frames:
            if stem_mode:
                last_stems = st
            return block
        out.append_array(block)
        if stem_mode:
            out_st.append_array(st)
    if stem_mode:
        last_stems = out_st
    return out

## A voice's stems for its last block; silent ones when it wrote none (no separation, engine OFF).
static func _stems_of(voice, frames: int) -> PackedFloat32Array:
    if voice.stems.size() == frames*5:
        return voice.stems
    var silent := PackedFloat32Array()
    silent.resize(frames*5)
    return silent
