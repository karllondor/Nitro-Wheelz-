extends SceneTree
## Exercise the production link codec and maps with deliberate send and poll
## delays. ENet rejoin / two-process gameplay has a separate integration test.
const Link = preload("res://scripts/net/snow_link.gd")
const Map = preload("res://scripts/winter/snow_map.gd")
const J = preload("res://scripts/winter/snow_journal.gd")

class Room:
    var is_host := false
    var local_index := 1
    var round_id := 7
    var other_id := 2
    var other := {}
    var reason := ""
    var packets: Array[PackedByteArray] = []
    func connected() -> bool:
        return reason.is_empty()
    func park_peer_loaded() -> bool:
        return connected()
    func is_park() -> bool:
        return true
    func send_snow(packet: PackedByteArray) -> void:
        packets.append(packet)
    func _lose(message: String) -> void:
        reason = message

var errors := 0
func check(ok: bool, message: String) -> void:
    if not ok:
        errors += 1
        push_error(message)

func link(host: bool) -> Link:
    var room := Room.new()
    room.is_host = host
    room.local_index = 0 if host else 1
    var result := Link.new()
    result.setup({"race_environment":{"winter":{"snow_map":Map.new()}},"winter_fx":null},room)
    return result

func stamp(index: int) -> PackedInt32Array:
    var x := 100+index%4*20
    var z := 40+(index/4)%32*4
    return PackedInt32Array([x,0,z,x,0,z+4,105,320,185,30,175,0])

func deliver(sender: Link, receiver: Link) -> void:
    for packet: PackedByteArray in sender.session.packets:
        receiver.receive(packet)
    sender.session.packets.clear()

func _initialize() -> void:
    var guest := link(false)
    var host := link(true)
    # A delayed sender has a real encoded backlog before its 20 Hz service
    # resumes. Deliver the resulting packet train in one receive poll.
    const TOTAL := 1200
    for index in TOTAL:
        guest.submit(index%4,stamp(index),12.5)
    var packets: Array[PackedByteArray] = []
    var peak_rows := 0
    for poll in TOTAL:
        if guest._queue.is_empty():
            break
        guest.flush()
        var count := 0
        for packet: PackedByteArray in guest.session.packets:
            count += (packet.size()-Link.HEADER)/J.ROW
            packets.append(packet)
        guest.session.packets.clear()
        peak_rows = maxi(peak_rows,count)
    check(guest._queue.is_empty(),"Every queued guest row was sent")
    check(peak_rows == Link.GUEST_ROWS_PER_FLUSH,"Guest flush respects the negotiated ceiling, including the first packet")
    for packet in packets:
        host.receive(packet)
    check(host.session.reason.is_empty() and host.received == Link.INPUT_BURST and host.sequence == host.received,
        "Host applies only its work budget when an ordered packet train arrives together")
    var buffered := host._pending_input.size()/J.ROW
    check(host._input_received == TOTAL and buffered == TOTAL-Link.INPUT_BURST,"Accepted sequence includes deferred inputs")
    host.receive(packets[-1]) # duplicate, including previously accepted deferred rows
    check(host._input_received == TOTAL and host._pending_input.size()/J.ROW == buffered,"Duplicate input cannot enter the backlog twice")
    host.submit(1,stamp(2005),14.0) # explicit host stamp before the next deferred batch
    for tick in 130:
        host.flush()
        deliver(host,guest)
        guest.flush()
        deliver(guest,host)
    check(host.session.reason.is_empty() and guest.session.reason.is_empty(),"Both peers remain in the room while draining")
    check(host.received == TOTAL and guest.received == TOTAL+1 and host.sequence == guest.sequence and host.acknowledged == host.sequence,
        "Host order and final ACK include every contact exactly once")
    check(host.race.race_environment.winter.snow_map.snapshot() == guest.race.race_environment.winter.snow_map.snapshot(),
        "Two independent CPU maps converge including the host's interleaved wheel")
    var settled_sequence := host.sequence
    var late := link(false)
    host.abandon_transfer()
    host.start_catchup()
    deliver(host,late)
    # Commits exactly straddling the snapshot cut must follow its END. The
    # rejoined driver's private INPUT counter starts at zero again.
    for index in 9:
        late.submit(index%4,stamp(1700+index),10.0)
    late.flush()
    deliver(late,host)
    host.submit(0,stamp(1750),10.0)
    for interval in 20:
        host.flush()
        deliver(host,late)
        late.flush()
        deliver(late,host)
    check(late.checkpoints_received == 1 and host.sequence == settled_sequence+10 and host.sequence == late.sequence and host.acknowledged == late.sequence,
        "Rejoined guest acknowledges snapshot then both cars' subsequent rows")
    check(late.race.race_environment.winter.snow_map.snapshot() == host.race.race_environment.winter.snow_map.snapshot(),
        "Checkpoint, overlapping inputs and committed tail converge byte-for-byte")
    var overflow := link(true)
    for packet in packets:
        overflow.receive(packet)
    var next := TOTAL
    for poll in 2*Link.INPUT_BURST:
        if not overflow.session.connected():
            break
        var packet := packets[-1].duplicate()
        packet.encode_u32(6,next)
        overflow.receive(packet)
        next += (packet.size()-Link.HEADER)/J.ROW
    check(overflow.session.reason.contains("BACKLOG") and overflow._pending_input.size() <= Link.MAX_PENDING_INPUT,
        "Truly excessive inbound backlog fails visibly at its bounded capacity")
    overflow.reset()
    overflow.session.reason = ""
    overflow.session.round_id += 1
    overflow.receive(packets[0])
    check(overflow._pending_input.is_empty() and overflow._input_received == 0 and overflow.sequence == 0,"New round clears backlog and ignores stale packets")
    guest._queue.resize(Link.MAX_DELTA_QUEUE)
    guest.submit(1,stamp(1),12.5)
    check(guest.session.reason.contains("BACKLOG"),"Exhausted guest queue does not silently discard an imprint")
    print("SNOW_PACING guest_backlog=",TOTAL," max_guest_rows_per_flush=",peak_rows," host_immediate=",Link.INPUT_BURST,
        " host_deferred=",buffered," settled_sequence=",settled_sequence," rejoin_sequence=",late.sequence," ack=",host.acknowledged," overflow_rows=",Link.MAX_PENDING_INPUT/J.ROW)
    print("PASS: bounded snow backlog, duplicate rejection, convergence, final ACK and stale round" if errors == 0 else "FAIL: snow pacing")
    quit(int(errors != 0))
