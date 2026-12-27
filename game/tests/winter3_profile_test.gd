extends SceneTree
## Grid halos, finite tyre width, version-one legacy checkpoints and optional
## detail must all survive a round trip at exactly the same grid addresses.
const Map = preload("res://scripts/winter/snow_map.gd")
const Net = preload("res://scripts/net/snow_link.gd")
const Side := Map.Profile.SIDE
var errors := 0

func check(ok: bool, label: String) -> void:
    if not ok:
        errors += 1
        push_error(label)

func _initialize() -> void:
    var map := Map.new()
    var row := PackedInt32Array([1600,5,590,1600,5,980,117,315,164,56,184,0])
    map.apply_stamp(row)
    var left := map.profile_bytes(Vector3i.ZERO)
    var right := map.profile_bytes(Vector3i(1,0,0))
    check(left.size()==Map.Profile.BYTES and right.size()==Map.Profile.BYTES,"Both adjacent pages are populated")
    if not left.is_empty() and not right.is_empty():
        for y in Side:
            for i in 4:
                check(left[(y*Side+Side-2)*2+i]==right[(y*Side)*2+i],"Two-channel seam halo")
        var width := 0
        var y := 201
        for x in range(-8,8):
            var sample_index := ((y*Side)+(Side-1+x if x<0 else 1+x))*2
            var cut: int = left[sample_index] if x<0 else right[sample_index]
            width += int(cut>16)
        print("WINTER3_TYRE measured_mm=",width*40," nominal_mm=234 sample_pitch_mm=40")
        check(abs(width*40-234)<=40,"Coverage spans one real tyre within a 40 mm sample")
    var full := map.snapshot(true)
    var old := map.snapshot()
    var copy := Map.new()
    check(copy.restore(Net._decode_snapshot(Net._encode_snapshot(full))) and copy.snapshot(true)==full,"Negotiated snapshot round trip")
    check(copy.restore(Net._decode_snapshot(Net._encode_snapshot(old))) and copy.snapshot()==old and copy.snapshot(true).profiles.is_empty(),"Legacy snapshot round trip")
    full.profiles[Vector3i(99,0,0)] = PackedByteArray([1,2,3])
    check(not copy.restore(full) and copy.snapshot()==old,"Invalid sidecar rejected before changing the map")
    map.focus(Vector3(200,0,200))
    check(map.profile_bytes(Vector3i.ZERO)==left and map.profile_bytes(Vector3i(1,0,0))==right,"Cold profiles round trip exactly")
    if errors==0:
        print("PASS: profile seam, tyre width, optional checkpoint, atomic restore and cold return")
    quit(int(errors>0))
