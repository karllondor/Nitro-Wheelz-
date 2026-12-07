extends SceneTree
## Real authored overpass at (0,0): drive the upper deck, then the lower tunnel.
const Lab = preload("res://scripts/world/multilevel/crossover_lab.gd")
const Season = preload("res://scripts/winter/season.gd")
var failures := 0

func _initialize() -> void:
    call_deferred("run")

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        push_error(message)

func capture(lab: Lab, tag: String, eye: Vector3, target: Vector3) -> void:
    var folder := OS.get_environment("CROSSOVER_CAPTURE")
    if folder.is_empty():
        return
    DirAccess.make_dir_recursive_absolute(folder)
    lab.camera.position = eye
    lab.camera.look_at(target)
    lab._process(0)
    for i in 4:
        await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png(folder.path_join(tag+".png")) == OK,"Write bridge/tunnel frame")

func run() -> void:
    Season.select(Season.Id.WINTER)
    var lab := Lab.new()
    root.add_child(lab)
    lab.set_physics_process(false)
    lab.set_process(false)
    var points := lab.adapter.route
    var upper: Dictionary = points.frame("high-deck",0.5)
    var lower: Dictionary = points.frame("low-pass",0.5)
    var bore: Dictionary = points.frame("stone-bore",0.5)
    check(lab.winter.exposure(Vector2.ZERO,upper.position.y) == 1.0,"Bridge top receives fresh snow")
    check(lab.winter.exposure(Vector2.ZERO,lower.position.y) == 0.0,"Bridge shades the lower crossing")
    check(lab.winter.exposure(Vector2(bore.position.x,bore.position.z),bore.position.y) == 0.0,"Tunnel roof covers its floor")
    lab.place(points.frame("high-deck",0.23),1)
    await capture(lab,"bridge-fresh",Vector3(-16,21,15),Vector3(2,9,0))
    lab.model.velocity = lab.model.forward()*9.0
    for tick in 200:
        lab.drive(1.0/120.0,0,0.25,0,0)
    var map = lab.winter.snow_map
    var depth := 55.0
    for z in range(-20,21):
        depth = minf(depth,map.depth_mm(Vector3(0,upper.position.y,z*0.1)))
    check(depth < 50,"Real wheel contact deforms the upper deck")
    await capture(lab,"bridge-tracks",Vector3(-16,21,15),Vector3(2,9,0))
    var before: Dictionary = map.snapshot()
    lab.place(points.frame("stone-bore",0.35),1)
    lab.model.velocity = lab.model.forward()*6.0
    for tick in 75:
        lab.drive(1.0/120.0,0,0.1,0,0)
    await capture(lab,"tunnel-shelter",Vector3(1.4,4.5,-58),Vector3(0,2.8,-38))
    check(map.snapshot() == before,"Driving inside the bore emits no snow impressions")
    for z in range(-20,21):
        check(is_equal_approx(map.depth_mm(Vector3(0,lower.position.y,z*0.1)),55.0),"Lower floor never receives upper wheel data")
    check(lab.model.contact.is_equal_approx(Vector4(1,0,0,0)),"Sheltered wheels run on dry asphalt")
    print("CROSSOVER_SNOW ",JSON.stringify({"upper_y":upper.position.y,"lower_y":lower.position.y,
        "minimum_upper_depth_mm":depth,"after_bore":map.stats(),"bore_grip":str(lab.model.contact)}))
    lab.restart(false)
    check(map.stats().chunks == 0,"A new run starts fresh")
    lab.free()
    if failures == 0:
        print("PASS: independent bridge contact, roof exposure, dry tunnel and fresh restart")
    quit(int(failures>0))
