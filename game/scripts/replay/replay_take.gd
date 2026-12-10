extends RefCounted
## The recording is data only. Streams use seconds from the solo run clock.
## Packed pose/visual rows keep five minutes at 30 Hz under 1 MiB, before events.
const HZ := 30
const MAX_SECONDS := 600
const MAX_FRAMES := MAX_SECONDS * HZ + 2
enum {T, X, Y, Z, QX, QY, QZ, QW, STEER, SPIN, RPM, GAS, BRAKE, HANDBRAKE,
    SPEED, DRIFT, FLAGS, LAMPS, ARC, SCRAPE, WIDTH}
enum {REVERSE = 1, SMOKE = 2, CUT = 4, SKID = 8}
const MARK_WIDTH := 7 # seconds, break, segment, left XZ, right XZ
enum {VT, PHASE, POPUP, PRESET, CLOUDS, VISUAL_WIDTH}
## Preserve an unchanged serialized header, including numeric representation and extension metadata.
var source_header := PackedByteArray()
var meta: Dictionary
var frames := PackedFloat32Array()
var impacts := PackedFloat32Array() # seconds, impact speed
var marks := PackedFloat32Array()
## Optional version-2 stream. Pose rows retain their version-1 layout.
## seconds, absolute cloud phase, pop-up fraction, time preset, cloud visibility.
var visuals := PackedFloat32Array()
## Exact 120 Hz run-clock timestamps of alternating smoke on/off edges.
## An empty stream on a legacy file falls back to the pose flags.
var smoke_edges := PackedFloat32Array()
# These are the #136 wire fields. The Winter module owns the contact payload.
var rear_spin := PackedFloat32Array()
var dynamic_snow := false
var snow_events := PackedByteArray()
var error := ""

func count() -> int:
    return frames.size() / WIDTH

## QA69 writes v2. The store assigns the actual version after validating a file.
var format_version := 2

func duration() -> float:
    return frames[frames.size() - WIDTH] if not frames.is_empty() else 0.0

static func upper(stream: PackedFloat32Array, stride: int, seconds: float) -> int:
    var low := 0
    var high := stream.size() / stride
    while low < high:
        var mid := (low + high) / 2
        if stream[mid * stride] <= seconds:
            low = mid + 1
        else:
            high = mid
    return low

func sample(seconds: float) -> PackedFloat32Array:
    var i := maxi(0, upper(frames, WIDTH, seconds) - 1) * WIDTH
    var row := frames.slice(i, i + WIDTH)
    var j := i + WIDTH
    if j >= frames.size() or int(frames[j + FLAGS]) & CUT:
        return row
    var weight := clampf((seconds - row[T]) / (frames[j] - row[T]), 0.0, 1.0)
    var rot := rotation_of(row).slerp(rotation_of(frames, j), weight)
    for key in [X, Y, Z, STEER, SPIN, RPM, GAS, BRAKE, HANDBRAKE, SPEED, DRIFT, SCRAPE]:
        row[key] = lerpf(row[key], frames[j + key], weight)
    row[QX] = rot.x
    row[QY] = rot.y
    row[QZ] = rot.z
    row[QW] = rot.w
    return row

func rear_angle(seconds: float, fallback: float) -> float:
    if rear_spin.is_empty():
        return fallback
    var i := maxi(0,upper(frames,WIDTH,seconds)-1)
    if i+1 >= count() or int(frames[(i+1)*WIDTH+FLAGS]) & CUT:
        return rear_spin[i]
    var t := inverse_lerp(frames[i*WIDTH],frames[(i+1)*WIDTH],seconds)
    return lerpf(rear_spin[i],rear_spin[i+1],clampf(t,0,1))

func visual_state(seconds: float) -> Dictionary:
    var atmosphere: Dictionary = meta.get("atmosphere", {})
    var state := {"phase_seconds":float(atmosphere.get("phase_seconds",0.0)),
        "popup_open":-1.0, "preset":int(meta.preset), "clouds":bool(atmosphere.get("clouds",true))}
    if atmosphere.has("seed"):
        state["seed"] = int(atmosphere.seed)
    if visuals.is_empty():
        # Old recordings have no captured wind phase. Give them a stable clock
        # on pause/seek, rather than allowing a new wall clock to drift.
        if state.clouds:
            state.phase_seconds += clampf(seconds,0.0,duration())
        return state
    var frame := maxi(0,upper(visuals,VISUAL_WIDTH,seconds)-1)
    var i := frame*VISUAL_WIDTH
    var j := i+VISUAL_WIDTH
    var phase := visuals[i+PHASE]
    var popup := visuals[i+POPUP]
    if j < visuals.size() and not (int(frames[(frame+1)*WIDTH+FLAGS]) & CUT):
        var weight := clampf((seconds-visuals[i])/(visuals[j]-visuals[i]),0.0,1.0)
        phase = lerpf(phase,visuals[j+PHASE],weight)
        popup = lerpf(popup,visuals[j+POPUP],weight)
    state.phase_seconds = phase
    state.popup_open = popup
    state.preset = int(visuals[i+PRESET])
    state.clouds = visuals[i+CLOUDS] > 0.5
    return state

static func rotation_of(row: PackedFloat32Array, offset := 0) -> Quaternion:
    return Quaternion(row[offset+QX], row[offset+QY], row[offset+QZ], row[offset+QW]).normalized()

static func position_of(row: PackedFloat32Array, offset := 0) -> Vector3:
    return Vector3(row[offset+X], row[offset+Y], row[offset+Z])

func validate() -> bool:
    if frames.size() % WIDTH or count() < 2 or count() > MAX_FRAMES:
        return false
    if frames[0] != 0.0 or duration() > MAX_SECONDS or duration() <= 0:
        return false
    for pair in [[frames, WIDTH], [marks, MARK_WIDTH], [impacts, 2]]:
        var stream: PackedFloat32Array = pair[0]
        var stride: int = pair[1]
        if stream.size() % stride or stream.size() / stride > MAX_SECONDS * 120 + 2:
            return false
        var last := -1.0
        for i in range(0, stream.size(), stride):
            if stream[i] < 0 or stream[i] < last or stream[i] > duration():
                return false
            if stride == WIDTH:
                var q := Quaternion(stream[i+QX], stream[i+QY], stream[i+QZ], stream[i+QW])
                if last == stream[i] or absf(q.length_squared()-1.0) > 0.005:
                    return false
            last = stream[i]
            for k in stride:
                if not is_finite(stream[i+k]):
                    return false
    if not rear_spin.is_empty():
        if rear_spin.size() != count():
            return false
        for angle in rear_spin:
            if not is_finite(angle):
                return false
    if dynamic_snow:
        var conditions = meta.get("conditions")
        if not conditions is Dictionary or conditions.get("season") != "WINTER" or rear_spin.is_empty():
            return false
        # Without the optional lab, preserve bounded opaque rows for a future
        # Winter build. Only its own codec can interpret or apply a contact.
        if snow_events.size() % 35 or snow_events.size() > (MAX_SECONDS*120+4)*35:
            return false
        var journal_path := "res://scripts/winter/snow_journal.gd"
        if ResourceLoader.exists(journal_path) and not load(journal_path).valid_timeline(snow_events,duration()):
            return false
    elif not snow_events.is_empty():
        return false
    if smoke_edges.size() > MAX_SECONDS * 120 + 2:
        return false
    var previous := -1.0
    for edge in smoke_edges:
        if not is_finite(edge) or edge < 0 or edge <= previous or edge > duration():
            return false
        previous = edge
    if not visuals.is_empty():
        if visuals.size() != count()*VISUAL_WIDTH:
            return false
        for frame in count():
            var i := frame*VISUAL_WIDTH
            for k in VISUAL_WIDTH:
                if not is_finite(visuals[i+k]):
                    return false
            if visuals[i] != frames[frame*WIDTH] or visuals[i+PHASE] < 0.0 \
                    or visuals[i+POPUP] < 0.0 or visuals[i+POPUP] > 1.0 \
                    or visuals[i+PRESET] != floorf(visuals[i+PRESET]) \
                    or int(visuals[i+PRESET]) not in range(4) or visuals[i+CLOUDS] not in [0.0,1.0]:
                return false
    return true
