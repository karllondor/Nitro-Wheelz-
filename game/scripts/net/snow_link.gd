extends RefCounted
## Reliable binary wheel segments share the ordered control channel. The host
## applies both players' input, then sends that exact order back to the guest.
## A late join receives one compressed CPU checkpoint, paced across ticks.
const Journal = preload("res://scripts/winter/snow_journal.gd")
const P = preload("net_protocol.gd")
enum { INPUT, COMMIT, BEGIN, PART, END, ACK, RESYNC, DETAIL_BEGIN, DETAIL_PART, DETAIL_END }
const HEADER := 10 # kind, operation, round (u32), offset or event index (u32)
const ROWS := 16
const PART_BYTES := P.MAX_CONTROL_BYTES-HEADER
const MAX_CHECKPOINT := 49*1024*1024
const MAX_DELTA_QUEUE := 8192*Journal.ROW
const PARTS_PER_FLUSH := 8
const GUEST_ROWS_PER_FLUSH := 8   # up to 160/s at 20 Hz; normal driving produces 80/s
const HOST_ROWS_PER_FLUSH := 16  # room to drain a legitimate guest backlog
const INPUT_BURST := 512         # a little over six seconds of ordinary input
const MAX_PENDING_INPUT := 2*INPUT_BURST*Journal.ROW
var session
var race
var sequence := 0
var acknowledged := 0
var bytes_sent := 0
var received := 0
var checkpoints_received := 0
var last_checkpoint_bytes := 0
var _queue := PackedByteArray()
var _outgoing := PackedByteArray()
var _incoming := PackedByteArray()
var _pending_input := PackedByteArray()
# Large optical checkpoints stream one independently validated tile at a time.
# Live wheel commits always lead; a changed tile is retried at the queue tail.
const MONOLITHIC_LIMIT := PART_BYTES*PARTS_PER_FLUSH*40
var _detail_keys: Array[Vector3i] = []
var _detail_key := Vector3i.ZERO
var _detail_revision := -1
var _detail_data := PackedByteArray()
var _detail_offset := 0
var _detail_expected := 0
var profiles_received := 0
var _join_offset := -1
var _join_sequence := 0
var _incoming_size := 0
var _input_sent := 0
var _input_received := 0          # accepted transport rows, including queued work
var _last_resync_msec := -5000
var _input_budget := INPUT_BURST
var _awaiting := false
var _last_ack := 0
var _ack_ticks := 0

func setup(owner, room) -> void:
    race = owner
    session = room

func reset() -> void:
    sequence = 0
    acknowledged = 0
    _last_ack = 0
    _ack_ticks = 0
    abandon_transfer()

func abandon_transfer() -> void:
    _detail_keys.clear()
    _reset_detail()
    _queue.clear()
    _input_sent = 0
    _input_received = 0
    _input_budget = INPUT_BURST
    _pending_input.clear()
    _incoming_size = 0
    _incoming.clear()
    _outgoing.clear()
    _join_offset = -1
    _awaiting = false

func _live() -> bool:
    return session.connected() and (session.park_peer_loaded() if session.is_park() else session.other_id != 0 or not session.is_host)

func submit(wheel: int, stamp: PackedInt32Array, speed: float) -> void:
    var row := Journal.encode(wheel,stamp,0.0,speed,session.local_index)
    if row.is_empty():
        return
    if session.is_host:
        _author(row)
    elif _live():
        if _queue.size() >= MAX_DELTA_QUEUE:
            session._lose("SNOW INPUT BACKLOG EXCEEDS THE ROOM LIMIT")
            return
        _queue.append_array(row)
    elif not session.connected():
        _apply(row,0,true)

func _apply(bytes: PackedByteArray, offset: int, authoritative: bool) -> int:
    var stamp := Journal.stamp_at(bytes,offset)
    var removed: float = race.race_environment.winter.snow_map.apply_stamp(stamp)
    var quantized := clampi(roundi(removed*255.0),0,255)
    if authoritative:
        bytes[offset+30] = quantized
    if race.winter_fx != null:
        var slot := floori((race.powder_clock+0.000001)*race.winter_fx.HZ)
        Journal.apply_fx(race.winter_fx,slot,bytes,offset,stamp)
    return quantized

func _author(row: PackedByteArray) -> void:
    row[30] = _apply(row,0,true)
    sequence += 1
    if _live():
        if _queue.size() >= MAX_DELTA_QUEUE:
            # The guest could not drain an earlier checkpoint; supersede it
            # with the authoritative state including this contact.
            start_catchup()
        else:
            _queue.append_array(row)

func start_catchup() -> void:
    if not session.is_host or not _live() or race.race_environment.winter == null:
        return
    var capability: int = int(session.other.get("snow_profile",0)) if "other" in session else 0
    var snap: Dictionary = race.race_environment.winter.snow_map.snapshot(capability>0)
    var payload := _encode_snapshot(snap)
    if payload.is_empty():
        session._lose("SNOW CHECKPOINT EXCEEDS THE ROOM LIMIT")
        return
    last_checkpoint_bytes = payload.size()
    _detail_keys.clear()
    _reset_detail()
    if capability>=2 and payload.size()>MONOLITHIC_LIMIT and snap.has("profiles"):
        _detail_keys.assign(snap.profiles.keys())
        payload = _encode_snapshot({"chunks":snap.chunks})
    _outgoing = payload
    _queue.clear()
    _join_offset = 0
    _join_sequence = sequence
    var size := PackedByteArray()
    size.resize(4)
    size.encode_u32(0,payload.size())
    _send(BEGIN,sequence,size)

func flush() -> void:
    if not _live():
        return
    if session.is_host:
        _input_budget = mini(INPUT_BURST,_input_budget+HOST_ROWS_PER_FLUSH)
        if not _pending_input.is_empty():
            var n := mini(_input_budget,_pending_input.size()/Journal.ROW)
            _apply_guest_rows(_pending_input,0,n)
            _pending_input = _pending_input.slice(n*Journal.ROW)
    elif not _awaiting and sequence != _last_ack:
        _ack_ticks += 1
        if _ack_ticks >= 4:
            # Also acknowledge a final partial batch after both cars stop.
            _last_ack = sequence
            _ack_ticks = 0
            _send(ACK,sequence)
    var primary_busy := _join_offset >= 0
    if primary_busy and session.is_host:
        for part in PARTS_PER_FLUSH:
            var n := mini(PART_BYTES,_outgoing.size()-_join_offset)
            _send(PART,_join_offset,_outgoing.slice(_join_offset,_join_offset+n))
            _join_offset += n
            if _join_offset == _outgoing.size():
                _send(END,_join_sequence)
                _outgoing.clear()
                _join_offset = -1
                break
        if _join_offset >= 0:
            return
    var offset := 0
    # A guest catching up may need several batches. The live 20 Hz path
    # typically emits a single four- or eight-wheel packet per interval.
    var budget := (4*ROWS if session.is_host else GUEST_ROWS_PER_FLUSH)*Journal.ROW
    var limit := mini(_queue.size(),budget)
    while offset < limit:
        var n := mini(ROWS*Journal.ROW,limit-offset)
        var first := sequence-(_queue.size()-offset)/Journal.ROW if session.is_host else _input_sent
        _send(COMMIT if session.is_host else INPUT,first,_queue.slice(offset,offset+n))
        if not session.is_host:
            _input_sent += n/Journal.ROW
        offset += n
    if offset > 0:
        _queue = _queue.slice(offset)

    if session.is_host and not primary_busy and _queue.is_empty():
        _send_detail()

func _reset_detail() -> void:
    _detail_data = PackedByteArray()
    _detail_offset = 0
    _detail_expected = 0
    _detail_revision = -1

func _send_detail() -> void:
    var map = race.race_environment.winter.snow_map
    if _detail_revision >= 0 and map.chunk_revision(_detail_key) != _detail_revision:
        _detail_keys.append(_detail_key)
        _reset_detail()
    if _detail_revision < 0:
        if _detail_keys.is_empty():
            return
        _detail_key = _detail_keys.pop_front()
        var raw: PackedByteArray = map.profile_bytes(_detail_key)
        if raw.is_empty():
            return
        _detail_data = raw.compress(map.CODEC)
        _detail_revision = map.chunk_revision(_detail_key)
        var info := PackedByteArray()
        info.resize(16)
        info.encode_s32(0,_detail_key.x)
        info.encode_s32(4,_detail_key.y)
        info.encode_s32(8,_detail_key.z)
        info.encode_u32(12,_detail_data.size())
        _send(DETAIL_BEGIN,sequence,info)
    for i in PARTS_PER_FLUSH:
        var next := mini(_detail_offset+PART_BYTES,_detail_data.size())
        _send(DETAIL_PART,_detail_offset,_detail_data.slice(_detail_offset,next))
        _detail_offset = next
        if next == _detail_data.size():
            _send(DETAIL_END,sequence)
            _reset_detail()
            break

func _receive_detail(op: int, index: int, bytes: PackedByteArray) -> void:
    if session.is_host or _awaiting:
        return
    var size := bytes.size()-HEADER
    var map = race.race_environment.winter.snow_map
    match op:
        DETAIL_BEGIN:
            if size!=16 or index!=sequence:
                return
            _reset_detail()
            var key := Vector3i(bytes.decode_s32(HEADER),bytes.decode_s32(HEADER+4),bytes.decode_s32(HEADER+8))
            var n := int(bytes.decode_u32(HEADER+12))
            if map.chunk_revision(key)<=0 or n<=0 or n>Journal.SnowMap.Profile.BYTES+1024:
                return
            _detail_key = key
            _detail_expected = n
        DETAIL_PART:
            if _detail_expected<=0 or index!=_detail_data.size() or size<=0 or index+size>_detail_expected:
                return
            _detail_data.append_array(bytes.slice(HEADER))
        DETAIL_END:
            if size==0 and index==sequence and _detail_expected>0 and _detail_data.size()==_detail_expected:
                if map.install_profile(_detail_key,_detail_data):
                    profiles_received += 1
            _reset_detail()

func _send(op: int, index: int, data := PackedByteArray()) -> void:
    var packet := PackedByteArray()
    packet.resize(HEADER)
    packet[0] = P.KIND_SNOW
    packet[1] = op
    packet.encode_u32(2,session.round_id)
    packet.encode_u32(6,index)
    packet.append_array(data)
    session.send_snow(packet)
    bytes_sent += packet.size()

func receive(bytes: PackedByteArray) -> void:
    if bytes.size() < HEADER or bytes.size() > P.MAX_CONTROL_BYTES or not _live() or race.race_environment.winter == null:
        return
    if int(bytes.decode_u32(2)) != session.round_id:
        return
    var op := int(bytes[1])
    var index := int(bytes.decode_u32(6))
    var length := bytes.size()-HEADER
    match op:
        DETAIL_BEGIN, DETAIL_PART, DETAIL_END:
            _receive_detail(op,index,bytes)
        INPUT, COMMIT:
            if (op == INPUT) != bool(session.is_host) or length == 0 or length % Journal.ROW or length > ROWS*Journal.ROW:
                return
            if op == INPUT and index != _input_received:
                return
            if op == COMMIT and (index != sequence or _awaiting):
                if not _awaiting and index > sequence:
                    _awaiting = true
                    _send(RESYNC,sequence)
                return
            for i in range(HEADER,bytes.size(),Journal.ROW):
                if not Journal.valid_row(bytes,i) or (op == INPUT and int(bytes[i+27])/4 != 1):
                    return
            if op == INPUT:
                var rows := length/Journal.ROW
                # ENet may deliver several seconds in one poll after a stall.
                # Preserve their order while limiting work, including when the
                # next packets arrive before the previous ones have been applied.
                var immediate := mini(rows,_input_budget) if _pending_input.is_empty() else 0
                if _pending_input.size()+(rows-immediate)*Journal.ROW > MAX_PENDING_INPUT:
                    session._lose("SNOW INPUT BACKLOG EXCEEDS THE ROOM LIMIT")
                    return
                _input_received += rows
                _apply_guest_rows(bytes,HEADER,immediate)
                if immediate < rows:
                    _pending_input.append_array(bytes.slice(HEADER+immediate*Journal.ROW))
            else:
                for i in range(HEADER,bytes.size(),Journal.ROW):
                    _apply(bytes,i,false)
                    sequence += 1
                    received += 1
        BEGIN:
            if session.is_host or length != 4:
                return
            var size := int(bytes.decode_u32(HEADER))
            if size < 4 or size > MAX_CHECKPOINT:
                return
            _reset_detail()
            _awaiting = true
            _join_offset = 0
            _join_sequence = index
            _incoming.clear()
            _incoming_size = size
        PART:
            if session.is_host or not _awaiting or _join_offset < 0 or index != _join_offset or length <= 0 or index+length > _incoming_size:
                return
            _incoming.append_array(bytes.slice(HEADER))
            _join_offset += length
        END:
            if session.is_host or not _awaiting or length != 0 or index != _join_sequence or _join_offset != _incoming_size:
                return
            var snap := _decode_snapshot(_incoming)
            if snap.is_empty() or not race.race_environment.winter.snow_map.restore(snap):
                session._lose("INVALID SNOW CHECKPOINT")
                return
            sequence = index
            checkpoints_received += 1
            _last_ack = index
            _ack_ticks = 0
            _awaiting = false
            _join_offset = -1
            _incoming.clear()
            _send(ACK,sequence)
        ACK:
            if session.is_host and length == 0 and index <= sequence:
                acknowledged = maxi(acknowledged,index)
        RESYNC:
            if session.is_host and length == 0 and index <= sequence and _join_offset < 0 and Time.get_ticks_msec()-_last_resync_msec > 2000:
                _last_resync_msec = Time.get_ticks_msec()
                start_catchup()

func _apply_guest_rows(data: PackedByteArray, offset: int, count: int) -> void:
    for i in range(offset,offset+count*Journal.ROW,Journal.ROW):
        _author(data.slice(i,i+Journal.ROW))
    _input_budget -= count
    received += count

static func _encode_snapshot(snap: Dictionary) -> PackedByteArray:
    var out := PackedByteArray()
    var chunks: Dictionary = snap.chunks
    if chunks.size() > 8192:
        return out
    if not _pack_tiles(out,chunks):
        return PackedByteArray()
    if snap.has("profiles") and not snap.profiles.is_empty():
        if not _pack_tiles(out,snap.profiles):
            return PackedByteArray()
    return out

static func _pack_tiles(out: PackedByteArray, chunks: Dictionary) -> bool:
    var header := out.size()
    out.resize(header+4)
    out.encode_u32(header,chunks.size())
    for key: Vector3i in chunks:
        var data: PackedByteArray = chunks[key]
        var offset := out.size()
        if offset+16+data.size() > MAX_CHECKPOINT:
            return false
        out.resize(offset+16)
        out.encode_s32(offset,key.x)
        out.encode_s32(offset+4,key.y)
        out.encode_s32(offset+8,key.z)
        out.encode_u32(offset+12,data.size())
        out.append_array(data)
    return true

static func _decode_snapshot(bytes: PackedByteArray) -> Dictionary:
    if bytes.size() < 4 or bytes.size() > MAX_CHECKPOINT:
        return {}
    var result := {"v":1}
    var offset := 0
    for field in ["chunks","profiles"]:
        if offset+4 > bytes.size():
            return {}
        var count := int(bytes.decode_u32(offset))
        offset += 4
        if count > 8192:
            return {}
        var tiles := {}
        for i in count:
            if offset+16 > bytes.size():
                return {}
            var key := Vector3i(bytes.decode_s32(offset),bytes.decode_s32(offset+4),bytes.decode_s32(offset+8))
            var n := int(bytes.decode_u32(offset+12))
            offset += 16
            var limit := 66000 if field == "chunks" else Journal.SnowMap.Profile.BYTES+1024
            if n == 0 or n > limit or n > bytes.size()-offset or tiles.has(key):
                return {}
            tiles[key] = bytes.slice(offset,offset+n)
            offset += n
        result[field] = tiles
        if offset == bytes.size():
            return result
    return {}
