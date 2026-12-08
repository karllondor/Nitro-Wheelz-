extends "res://scripts/audio/engine_comparison.gd"
## Reference host for the coordinator. Old trace columns 0..12 are unchanged.
## Optional OPUS factory returns a voice implementing the telemetry contract.
const ID := "ASTRA 2.1"
const PEER := "OPUS 2.1"
enum Extra { SIGNED_MPS=13, GRIP, BRAKE, HANDBRAKE, REAL_GEAR, REAL_CUT, PHASE, PROGRESS, DRIFT_DEG, STEER }
var independent := true
var peer_factory := Callable()
var road_provider := Callable()
var _start_seconds := -1.0
var _raw := PackedFloat64Array([0,1,0,0,0,0,0,0])
var _last_gas := 0.0
var _last_speed := 0.0
var _last_slip := 0.0

func _new_voice(id: String):
    if id == ID or id == PEER:
        var v
        if id == ID:
            if not _scripts.has(ID):
                _scripts[ID] = load("res://scripts/audio/variants/astra21/voice.gd")
            v = _scripts[ID].new()
            var car: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://cars/"+car_key+".json"))
            v.configure_car(car,car_key)
        else:
            v = peer_factory.call(profile,car_key)
        v.dynamics = independent
        return v
    return super._new_voice(id)

func select(id: String) -> void:
    if id == ID or (id == PEER and peer_factory.is_valid()):
        if id != selected:
            selected = id
            _trims.get_or_add(id,0.0)
            _request()
    else:
        super.select(id)

func set_comparison_mode(use_dynamics: bool) -> void:
    if independent != use_dynamics:
        independent = use_dynamics
        _request()
        _next_voice = stock if source == Source.LIVE and selected == "STOCK" else _new_voice(selected)

func reset() -> void:
    _start_seconds = -1.0
    _last_gas = 0.0
    _last_speed = 0.0
    _last_slip = 0.0
    _raw = PackedFloat64Array([0,1,0,0,0,0,0,0])
    super.reset()

func _copy_drive_state() -> void:
    if independent:
        if _voice.has_method("telemetry"):
            _feed(_voice,_raw,_last_speed,_last_gas,_last_slip,0.0)
        return
    super._copy_drive_state()

func _feed(v, raw: PackedFloat64Array, speed: float, gas: float, slip: float, dt: float) -> void:
    if v.has_method("telemetry"):
        v.telemetry(raw[0],raw[1],raw[2],raw[3],int(raw[4]),bool(raw[5]))
    if independent and v.has_method("set_engine_phase"):
        v.set_engine_phase(int(raw[6]),raw[7])
    v.set_state(speed,gas,slip,dt)

func tick(speed: float, gas: float, slip: float, dt: float) -> void:
    _last_gas = gas
    _last_speed = speed
    _last_slip = slip
    if _start_seconds >= 0.0 or gas > 0.05:
        _start_seconds = maxf(_start_seconds,0.0)+dt
    var phase := 0 if _start_seconds < 0 else (1 if _start_seconds < 0.60 else (2 if _start_seconds < 0.95 else 3))
    var progress := clampf(_start_seconds/0.6 if phase == 1 else (_start_seconds-0.6)/0.35,0,1)
    _raw = road_provider.call() if road_provider.is_valid() else PackedFloat64Array([speed/3.6,1,0,0,0,0])
    _raw.insert(6,phase)
    _raw.insert(7,progress)
    if recording:
        var n := roundi(_trace_frames+RATE*dt)-roundi(_trace_frames)
        _trace_frames += RATE*dt
        var row := PackedFloat64Array([n,speed,gas,slip,stock.rpm,stock.target_rpm,stock.load,stock.gear,stock.afterfire,stock.boost,stock._cut_timer,stock.squeal,stock.scrape_target])
        row.append_array(_raw)
        trace.append(row)
        if trace.size() >= MAX_TICKS or roundi(_trace_frames) >= MAX_FRAMES:
            record(false)
    if _source == Source.LIVE and _voice != stock:
        _feed(_voice,_raw,speed,gas,slip,dt)
        if not independent:
            super._copy_drive_state()

func _trace_tick() -> void:
    if not independent:
        super._trace_tick()
        return
    var row := trace[_index]
    _remaining = maxi(1,roundi(row[Field.FRAMES]))
    var raw := row.slice(Extra.SIGNED_MPS) if row.size() > Extra.PROGRESS else PackedFloat64Array([row[Field.SPEED]/3.6,1,0,0,0,0,3,1])
    _feed(_voice,raw,row[Field.SPEED],row[Field.THROTTLE],row[Field.SLIP],float(_remaining)/RATE)
    _index += 1

func _start_tick() -> void:
    if independent:
        super._start_tick()
        return
    # A common prescribed speed/charge sweep through the starting range.
    # DYNAMICS/STARTUP separately exercises each native starter mechanism.
    var t := float(_position)/RATE
    var idle: float = stock.idle_rpm
    var speed := lerpf(0.0,idle*0.24,smoothstep(0,0.18,t))
    speed = lerpf(speed,idle,smoothstep(0.60,0.95,t))
    _remaining = mini(368,START_FRAMES-_position)
    _voice.set_state(0,0,0,float(_remaining)/RATE)
    _voice.rpm = speed
    _voice.target_rpm = speed
    _voice.load = 0.2*smoothstep(0.60,0.85,t)*(1.0-smoothstep(0.85,1.20,t))
