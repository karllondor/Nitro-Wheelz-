extends RefCounted
## The recording is data only. All four streams use seconds from the solo run
## clock. Packed rows keep five minutes of 30 Hz poses under 1 MiB.
const HZ := 30
const MAX_SECONDS := 600
const MAX_FRAMES := MAX_SECONDS * HZ + 2
enum {T, X, Y, Z, QX, QY, QZ, QW, STEER, SPIN, RPM, GAS, BRAKE, HANDBRAKE,
    SPEED, DRIFT, FLAGS, LAMPS, ARC, SCRAPE, WIDTH}
enum {REVERSE = 1, SMOKE = 2, CUT = 4, SKID = 8}
const MARK_WIDTH := 7 # seconds, break, segment, left XZ, right XZ
var meta: Dictionary
var frames := PackedFloat32Array()
var impacts := PackedFloat32Array() # seconds, impact speed
var marks := PackedFloat32Array()
var error := ""

func count() -> int:
    return frames.size() / WIDTH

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
    return true
