extends RefCounted
## Routes the shared panel input to the independently delivered ASTRA voice.
const Voice = preload("voice.gd")
const Telemetry = preload("../opus21/opus21_telemetry.gd")

enum { REAL_GEAR = Telemetry.SIZE, REAL_CUT, START_PHASE, START_PROGRESS, SIZE }

static func create(_profile: Dictionary, car_key: String):
    var voice := Voice.new()
    var car: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://cars/%s.json" % car_key))
    voice.configure_car(car, car_key)
    return voice

static func drive(voice, dynamics: bool, frame: PackedFloat32Array,
        speed: float, gas: float, slip: float, dt: float) -> bool:
    voice.dynamics = dynamics
    if dynamics and frame.size() > Telemetry.VALID and frame[Telemetry.VALID] > 0.0:
        var extended := frame.size() >= SIZE
        voice.telemetry(frame[Telemetry.V_FWD], frame[Telemetry.REAR_TRACTION],
            frame[Telemetry.BRAKE], frame[Telemetry.HANDBRAKE],
            int(frame[REAL_GEAR]) if extended else 0, extended and frame[REAL_CUT] > 0.0)
        voice.set_engine_phase(int(frame[START_PHASE]) if extended else 3,
            frame[START_PROGRESS] if extended else 1.0)
    elif dynamics and frame.size() == 1:
        # An old trace has no road or engine-phase columns. Start it in RUN.
        voice.telemetry(speed / 3.6, 1.0, 0.0, 0.0)
        voice.set_engine_phase(3, 1.0)
    elif not dynamics and not frame.is_empty():
        voice.set_engine_phase(3, 1.0)
    voice.set_state(speed, gas, slip, dt)
    return dynamics

static func telemetry_from_row(row: PackedFloat64Array, at: int) -> PackedFloat32Array:
    if row.size() < at + Telemetry.SIZE or row[at + Telemetry.VALID] == 0:
        return PackedFloat32Array([0.0])
    var frame := PackedFloat32Array()
    frame.resize(row.size() - at)
    for index in frame.size():
        frame[index] = row[at + index]
    return frame
