extends RefCounted
## One contact encoding for the replay timeline and reliable LAN packets.
## World positions are centimetres. Short segment deltas avoid repeating the
## high bytes of the three coordinates while preserving the physics integers.
const SnowMap = preload("res://scripts/winter/snow_map.gd")
const ROW := 31
const TIMED_ROW := 4 + ROW
const MAX_RATE := 4 * 30
const MAX_STAMPS := MAX_RATE * 600 + 4
const MAX_POS_CM := 3200000
const MAX_SEGMENT_CM := 2500

static func valid(stamp: PackedInt32Array) -> bool:
    if not SnowMap.valid_stamp(stamp):
        return false
    var length_squared := 0
    for axis in 3:
        if absi(stamp[axis]) > MAX_POS_CM or absi(stamp[axis+3]) > MAX_POS_CM:
            return false
        var delta := stamp[axis+3] - stamp[axis]
        if absi(delta) > MAX_SEGMENT_CM:
            return false
        length_squared += delta * delta
    return length_squared <= MAX_SEGMENT_CM * MAX_SEGMENT_CM and absi(stamp[11]) <= 18000

static func encode(wheel: int, stamp: PackedInt32Array, amount: float, speed: float, source := 0) -> PackedByteArray:
    if not valid(stamp) or wheel not in range(4) or source not in range(2) or not is_finite(amount) or not is_finite(speed):
        return PackedByteArray()
    var bytes := PackedByteArray()
    bytes.resize(ROW)
    for axis in 3:
        bytes.encode_s32(4*axis, stamp[axis])
        bytes.encode_s16(12+2*axis, stamp[3+axis]-stamp[axis])
    bytes.encode_u16(18,stamp[6])
    bytes.encode_u16(20,stamp[7])
    bytes[22] = stamp[8]
    bytes[23] = stamp[9]+127
    bytes[24] = stamp[10]
    bytes.encode_s16(25,stamp[11])
    bytes[27] = wheel + 4 * source
    bytes.encode_u16(28,clampi(roundi(absf(speed)*100.0),0,15000))
    bytes[30] = clampi(roundi(amount*255.0),0,255)
    return bytes

static func stamp_at(data: PackedByteArray, i: int) -> PackedInt32Array:
    var stamp := PackedInt32Array()
    stamp.resize(12)
    for axis in 3:
        stamp[axis] = data.decode_s32(i+4*axis)
        stamp[3+axis] = stamp[axis]+data.decode_s16(i+12+2*axis)
    stamp[6] = data.decode_u16(i+18)
    stamp[7] = data.decode_u16(i+20)
    stamp[8] = data[i+22]
    stamp[9] = int(data[i+23])-127
    stamp[10] = data[i+24]
    stamp[11] = data.decode_s16(i+25)
    return stamp

static func valid_row(data: PackedByteArray, i: int) -> bool:
    return i >= 0 and i+ROW <= data.size() and data[i+27] < 8 and data.decode_u16(i+28) <= 15000 and valid(stamp_at(data,i))

static func apply_fx(fx, slot: int, data: PackedByteArray, i: int, stamp: PackedInt32Array) -> void:
    fx.stamp_segment(slot, int(data[i+27]) % 4, stamp, float(data[i+30])/255.0,
        float(data.decode_u16(i+28))/100.0, int(data[i+27]) / 4)

## Upper bound of event times; several wheels can touch on the same fixed tick.
static func upper(data: PackedByteArray, usec: int) -> int:
    var lo := 0
    var hi := data.size()/TIMED_ROW
    while lo < hi:
        var mid := (lo+hi)/2
        if int(data.decode_u32(mid*TIMED_ROW)) <= usec:
            lo = mid+1
        else:
            hi = mid
    return lo

static func valid_timeline(data: PackedByteArray, seconds: float) -> bool:
    if data.size() % TIMED_ROW != 0 or data.size() > MAX_STAMPS*TIMED_ROW:
        return false
    # Pose times are float32 and a 600s clip can round by 31 microseconds.
    var limit := roundi(seconds*1000000.0)+32
    var previous := -1
    for i in range(0,data.size(),TIMED_ROW):
        var timestamp := int(data.decode_u32(i))
        if timestamp < previous or timestamp > limit or not valid_row(data,i+4):
            return false
        previous = timestamp
    return true
