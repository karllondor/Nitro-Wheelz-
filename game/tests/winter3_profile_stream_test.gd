extends "res://tests/net_snow_pacing_test.gd"

func _initialize() -> void:
    var host := link(true)
    var guest := link(false)
    host.session.other["snow_profile"] = 2
    var map: Map = host.race.race_environment.winter.snow_map
    var rng := RandomNumberGenerator.new()
    rng.seed = 134
    for i in 2:
        var stamp_row := stamp(0)
        stamp_row[0] += i*1600
        stamp_row[3] += i*1600
        host.submit(0,stamp_row,2.0)
        # A hostile compression ratio exercises the complete bounded stream.
        var tile = map.detail_page(Vector3i(i,0,0))
        for k in range(0,tile.profile.size(),4):
            tile.profile.encode_u32(k,rng.randi())
    host.session.packets.clear()
    host.start_catchup()
    var max_bulk := 0
    var new_input_visible := false
    var primary_seen := false
    for tick in 250:
        host.flush()
        var bulk := 0
        for packet in host.session.packets:
            bulk += int(packet[1] in [Link.PART,Link.DETAIL_PART])
        max_bulk = maxi(max_bulk,bulk)
        deliver(host,guest)
        if tick == 5:
            primary_seen = guest.checkpoints_received == 1 and guest.profiles_received == 0
            # Invalidate the partially transmitted tile, then continue driving
            # normally on the guest while the other profile is still streaming.
            host.submit(0,stamp(2),14.0)
            guest.submit(1,stamp(3),15.0)
        guest.flush()
        deliver(guest,host)
        if tick == 10:
            new_input_visible = host.sequence==guest.sequence and guest.profiles_received==0
        if guest.profiles_received==2:
            break
    check(primary_seen and new_input_visible,"Physical checkpoint and live commits precede optical transfer")
    check(max_bulk<=Link.PARTS_PER_FLUSH,"Aggregate checkpoint payload respects original packet ceiling")
    check(guest.profiles_received==2 and map.snapshot(true)==guest.race.race_environment.winter.snow_map.snapshot(true),
        "Both pages equal host after changing a partially transmitted tile")
    print("WINTER3_STREAM ",host.last_checkpoint_bytes," bytes; ",max_bulk," bulk parts per service interval")
    if errors==0:
        print("PASS: progressive detail, live input, bounded bandwidth and replacement of stale tiles")
    quit(int(errors>0))
