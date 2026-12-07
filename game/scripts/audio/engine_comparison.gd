extends RefCounted
## In-run listening source for the existing drive audio player. The QA synth
## remains the race's RPM/gear witness even during an isolated audition.
const Stock = preload("res://scripts/audio/engine_synth.gd")
const OpusProfiles = preload("res://scripts/audio/variants/opus/profiles.gd")
const AstraProfiles = preload("res://scripts/audio/variants/astra/profiles.gd")
const VOICES := ["STOCK", "OPUS", "ASTRA"]
const RATE := 22050
const RAMP := 330 # 15 ms out, then 15 ms in, in the same generator
const MAX_TICKS := 960 # eight seconds at the race physics rate (120 Hz)
const MAX_FRAMES := 8 * RATE
const START_FRAMES := RATE * 2
enum Source { LIVE, TRACE, STARTUP }
enum Field { FRAMES, SPEED, THROTTLE, SLIP, RPM, TARGET_RPM, LOAD, GEAR, AFTERFIRE, BOOST, CUT_SECONDS, SQUEAL, SCRAPE }

signal audition_changed(voice: String, mode: int)
signal changed
var stock: Stock
var profile: Dictionary
var car_key: String
var selected := "STOCK"
var source := Source.LIVE
var _trims := {"STOCK":0.0, "OPUS":0.0, "ASTRA":0.0}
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

func _init(driver: Stock, settings: Dictionary, key: String) -> void:
    stock = driver
    _voice = stock
    profile = settings.duplicate(true)
    car_key = key

func _new_voice(id: String):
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
    return voice

func select(id: String) -> void:
    if id in VOICES and id != selected:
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
    if source == Source.LIVE and _source == Source.LIVE and selected == _playing:
        _next_voice = _voice
    else:
        _next_voice = _new_voice(selected)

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

func tick(speed: float, gas: float, slip: float, dt: float) -> void:
    if recording:
        var frames := roundi(_trace_frames + RATE * dt) - roundi(_trace_frames)
        _trace_frames += RATE * dt
        trace.append(PackedFloat64Array([frames, speed, gas, slip, stock.rpm, stock.target_rpm,
                stock.load, stock.gear, stock.afterfire, stock.boost, stock._cut_timer, stock.squeal, stock.scrape_target]))
        if trace.size() >= MAX_TICKS or roundi(_trace_frames) >= MAX_FRAMES:
            record(false)
    if _source == Source.LIVE and _voice != stock:
        _voice.set_state(speed, gas, slip, dt)
        _copy_drive_state()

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
    record(false)
    trace.clear()
    source = Source.LIVE
    _next_voice = stock if selected == "STOCK" else _new_voice(selected)
    _commit_source()
    _gain = 0.0
    changed.emit()

func set_trim(db: float) -> void:
    _trims[selected] = clampf(db, -18, 0)

func _commit_source() -> void:
    _source = source
    _playing = selected
    _pending = false
    _index = 0
    _position = 0
    _clip_pcm.clear()
    _remaining = 0
    _voice = _next_voice
    _next_voice = null
    _trim_gain = db_to_linear(_trims[_playing])
    if _source == Source.LIVE and _voice != stock:
        _copy_drive_state()
    audition_changed.emit(_playing, _source)

func active_variant() -> String:
    return _playing

func _trace_tick() -> void:
    var row := trace[_index]
    _remaining = maxi(1, roundi(row[Field.FRAMES]))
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
    _index += 1

func _start_tick() -> void:
    var sec := float(_position) / RATE
    var phase := 1 if sec < 0.60 else (2 if sec < 0.95 else 3)
    var progress := sec / 0.60 if phase == 1 else clampf((sec - 0.60) / 0.35, 0, 1)
    _remaining = mini(368, START_FRAMES - _position)
    if _playing != "STOCK":
        _voice.set_engine_phase(phase, progress)
    _voice.set_state(0.0, 0.0, 0.0, float(_remaining) / RATE)

func render(frames: int) -> PackedVector2Array:
    if _voice == stock and not _pending and _gain == 1.0 and _trim_gain == 1.0 and _trims["STOCK"] == 0.0:
        return stock.render(frames)
    var out := PackedVector2Array()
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
        var count := frames - out.size()
        if _source != Source.LIVE:
            count = mini(count, _remaining)
        if _pending:
            count = mini(count, maxi(1, ceili(_gain * RAMP)))
        var block: PackedVector2Array
        if _source == Source.LIVE:
            block = _voice.render(count)
        else:
            var offset := _clip_pcm.size() - _remaining
            block = _clip_pcm.slice(offset, offset + count)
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
        if _source != Source.LIVE:
            _remaining -= count
            _position += count
        if count == frames:
            return block
        out.append_array(block)
    return out
