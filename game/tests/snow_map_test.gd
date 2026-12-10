extends SceneTree
## Direct regression for the CPU snow field. Run on pinned Godot with --headless.
const Map := preload("res://scripts/winter/snow_map.gd")
var failures := 0

func expect(ok: bool, reason: String) -> void:
    if not ok:
        failures += 1
        push_error(reason)

func stamp(x: int, y: int, z0: int, z1: int, drift := false) -> PackedInt32Array:
    return PackedInt32Array([x,y,z0, x,y,z1, 125,315, 160, 109 if drift else 0, 222 if drift else 28, 0])

func _initialize() -> void:
    var field := Map.new()
    var center := Vector3(0.0625, 0.0, 2.0625)
    expect(field.stats().chunks == 0 and field.sample(center) == Map.FRESH and is_equal_approx(field.depth_mm(center),55.0), "Virgin 55mm cover with no allocated pages")
    expect(field.apply_stamp(stamp(6,0,0,0)) == 0.0 and field.stats().chunks == 0, "Stationary rolling wheel keeps fresh snow")
    var first := field.apply_stamp(stamp(6,0,0,500,true))
    var first_depth := field.depth_mm(center)
    var first_material := field.sample(center)
    var side := Vector3(0.3125,0,2.0625)
    var bank := field.depth_mm(side)
    var left_bank := field.depth_mm(Vector3(-0.1875,0,2.0625))
    expect(first > 0.15 and first_depth < 46 and first_depth > 5, "Drift opens a visible first rut")
    expect(bank > 55.0 and bank > left_bank, "Lateral motion piles more snow on the outside")
    for i in range(2, 480, 6):
        expect(field.depth_mm(Vector3(center.x,0.0,i*0.01)) < 54.0, "Continuous high-speed imprint at cm " + str(i))
    var second := field.apply_stamp(stamp(6,0,0,500,true))
    var second_depth := field.depth_mm(center)
    var second_material := field.sample(center)
    expect(second_depth < first_depth and second < first, "Second pass cuts deeper and throws less snow")
    var last := 0.0
    for i in 8:
        last = field.apply_stamp(stamp(6,0,0,500,true))
    expect(field.sample(center).x > 0.9 and last < first*0.2, "Ten drifting passes clear asphalt and exhaust the powder")
    expect(first_material.y > 0.25 and second_material.w > 0.12, "First pack gives way to a polished hard layer before asphalt")
    var final_depth := field.depth_mm(center)
    var bytes_before := var_to_bytes(field.snapshot())
    var peak_hot: int = field.stats().resident_bytes
    field.focus(Vector3(700,0,-710))
    var cold := field.stats()
    expect(cold.active_chunks == 0 and cold.compressed_chunks >= 2 and cold.compressed_bytes < peak_hot, "Leaving the area compresses altered pages")
    expect(is_equal_approx(field.depth_mm(center), final_depth), "Returning restores the original rut")
    expect(var_to_bytes(field.snapshot()) == bytes_before, "Cache eviction does not change canonical bytes")
    var restore_map := Map.new()
    expect(restore_map.restore(bytes_to_var(bytes_before)) and var_to_bytes(restore_map.snapshot()) == bytes_before, "Checkpoint roundtrip is lossless")
    expect(not restore_map.restore({"v":1,"chunks":{Vector3i.ZERO:PackedByteArray()}}) and var_to_bytes(restore_map.snapshot()) == bytes_before, "Invalid checkpoint is rejected atomically")
    expect(restore_map.sample(center + Vector3.UP*3) == Map.FRESH, "The deck above an identical XZ stays fresh")
    restore_map.apply_stamp(stamp(6,300,0,500))
    expect(restore_map.sample(center + Vector3.UP*3).y > 0.1 and restore_map.depth_mm(center) == final_depth, "Deck traffic does not stamp the road below")
    var slope := Map.new()
    var slope_stamp := stamp(-6,190,-100,100,true)
    slope_stamp[4] = 210
    slope.apply_stamp(slope_stamp)
    expect(slope.depth_mm(Vector3(-0.06,1.99,-0.1)) < 48 and slope.depth_mm(Vector3(-0.06,2.01,0.1)) < 48, "Sloping tyre mark crosses a layer boundary")
    var horizontal := PackedInt32Array([-2200,-330,-2200,1800,-330,1800,100,320,143,-113,220,4500])
    slope.apply_stamp(horizontal)
    for i in range(-2110,1700,37):
        expect(slope.depth_mm(Vector3(i*0.01,-3.3,i*0.01)) < 54, "Continuous diagonal across negative tile addresses")
    var repeated := Map.new()
    for i in 10:
        repeated.apply_stamp(stamp(6,0,0,500,true))
    expect(var_to_bytes(repeated.snapshot()) == bytes_before, "The same ordered wheel events reconstruct identical snow bytes")
    # About 100 km/h, only one page width of driving. Split the input into 60Hz wheel segments.
    var split := Map.new()
    for z in range(0,500,43):
        split.apply_stamp(stamp(6,0,z,mini(500,z+43),true))
    expect(absf(split.depth_mm(center) - first_depth) < 6.0, "Subdivision does not multiply pressure")
    # A shared endpoint splits a pressure dose over two packets. Centreline
    # depth should not show the former metre-spaced light/dark dashes.
    for degrees in [0,12,30,45]:
        var lane := Map.new()
        var d := Vector2(sin(deg_to_rad(degrees)),cos(deg_to_rad(degrees)))
        var origin := Vector2(0.0625,0.0625)
        for i in 12:
            var a := origin + d*(i*0.65)
            var b := origin + d*((i+1)*0.65)
            lane.apply_stamp(PackedInt32Array([roundi(a.x*100),5,roundi(a.y*100),roundi(b.x*100),5,roundi(b.y*100),
                105,300,140,97,180,(degrees+26)*100]))
        for i in range(1,11):
            var edge := origin+d*(i*0.65)
            var mid := edge+d*0.325
            expect(absf(lane.depth_mm(Vector3(edge.x,0.05,edge.y))-lane.depth_mm(Vector3(mid.x,0.05,mid.y))) < 1.0,
                "Packet boundaries keep pressure continuous at %d degrees" % degrees)
    var tour := Map.new()
    var stops := PackedVector3Array()
    for i in range(70):
        var x := 35+i*2200
        tour.apply_stamp(stamp(x,0,35,400,true))
        stops.append(Vector3(x*0.01,0,1.0))
    expect(tour.stats().active_chunks <= Map.HOT_LIMIT and tour.stats().compressed_chunks > Map.HOT_LIMIT,
        "Tour across 70 separate chunks retains bounded active memory")
    var tour_fingerprint := var_to_bytes(tour.snapshot())
    stops.reverse()
    for pos in stops:
        tour.focus(pos)
        expect(tour.depth_mm(pos) < 54.0, "Returning to every old page recovers compressed wheel history")
    expect(var_to_bytes(tour.snapshot()) == tour_fingerprint,"Visiting 70 pages in reverse preserves every byte")
    var started := Time.get_ticks_usec()
    var course := Map.new()
    for lap in 10:
        for tick in 420:
            var z := tick*22
            for x in [-76,76]:
                course.apply_stamp(stamp(x,0,z,z+22,lap%2==0))
                course.apply_stamp(stamp(x,0,z-245,z-223,lap%2==0))
        course.focus(Vector3(125,0,180))
    var us := Time.get_ticks_usec()-started
    print("SNOW_MAP_MEASURE ",JSON.stringify({"first_depth_mm":first_depth,"second_depth_mm":second_depth,"tenth_depth_mm":final_depth,
        "first_powder":first,"second_powder":second,"tenth_powder":last,"outside_bank_mm":bank,"inside_bank_mm":left_bank,
        "first_material":str(first_material),"second_material":str(second_material),"after_leave":cold,
        "course":course.stats(),"course_stamps":16800,"course_wall_ms":us/1000.0}))
    field.reset()
    expect(field.sample(center) == Map.FRESH and field.stats().chunks==0, "New session restores virgin snow")
    print("PASS: Snow deformation map" if failures == 0 else "FAIL: " + str(failures) + " snow map assertions")
    quit(1 if failures else 0)
