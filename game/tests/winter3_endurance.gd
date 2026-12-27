extends SceneTree
const Map = preload("res://scripts/winter/snow_map.gd")
const Link = preload("res://scripts/net/snow_link.gd")

func rss() -> int:
    var f := FileAccess.open("/proc/self/status",FileAccess.READ)
    if f == null:
        return 0
    while not f.eof_reached():
        var line := f.get_line()
        if line.begins_with("VmRSS:"):
            return line.split("kB")[0].split(":")[1].strip_edges().to_int()
    return 0

func _initialize() -> void:
    var map := Map.new()
    var samples := []
    var last := PackedVector3Array()
    last.resize(4)
    var began := Time.get_ticks_msec()
    var realtime := OS.get_environment("SNOW_REALTIME") == "1"
    for tick in range(36001):
        if realtime:
            OS.delay_msec(maxi(0,began+tick*50-Time.get_ticks_msec()))
        var a := float(tick)*0.034
        var centre := Vector3(sin(a)*16.0,0.05,sin(2*a)*7.0)
        var direction := Vector3(cos(a)*16.0,0,cos(2*a)*14.0).normalized()
        var right := direction.cross(Vector3.UP)
        for wheel in 4:
            var p := centre+direction*(1.21 if wheel < 2 else -1.21)+right*(0.71 if wheel%2 else -0.71)
            var q := last[wheel]
            if tick:
                map.apply_stamp(PackedInt32Array([roundi(q.x*100),5,roundi(q.z*100),roundi(p.x*100),5,roundi(p.z*100),
                    117,315,170,64,172,roundi(rad_to_deg(atan2(direction.x,direction.z))*100)]))
            last[wheel] = p
        if tick%1200 == 0:
            map.focus(centre)
            samples.append({"seconds":tick/20,"rss_kib":rss(),"state":map.stats()})
    var checkpoint := map.snapshot(true)
    var copy := Map.new()
    var ok := copy.restore(Link._decode_snapshot(Link._encode_snapshot(checkpoint))) and copy.snapshot(true)==checkpoint and int(samples[-1].rss_kib)>0
    var f := FileAccess.open(OS.get_environment("OUT_JSON"),FileAccess.WRITE)
    f.store_string(JSON.stringify({"samples":samples,"wall_ms":Time.get_ticks_msec()-began,"stamps":144000,"checkpoint_pass":ok},"  "))
    print("PASS: 1800 seconds at 20 Hz with four hubs and full checkpoint" if ok else "FAIL: checkpoint")
    quit(0 if ok else 1)
