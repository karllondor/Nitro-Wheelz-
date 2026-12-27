extends SceneTree
## Pulse/reuse/replay regression. Optional SPRAY_PIXELS directory exercises the
## native debug meter and verifies identical visible pixels after a backward seek.
const FX = preload("res://scripts/winter/winter_fx.gd")
const Meter = preload("res://tests/snow_spray_meter.gd")

class Roofs:
    func set_roofs(_material):
        pass

var fx: FX
var failures := 0

func check(ok: bool, message: String) -> void:
    if not ok:
        printerr("FAIL: ",message)
        failures += 1

func _initialize() -> void:
    run.call_deferred()

func schedule(first: int, last: int, source := 0) -> void:
    for slot in range(first,last+1):
        for wheel in 4:
            var along := 0.48*slot
            var x := (-0.74 if wheel%2 == 0 else 0.74) + along*0.36
            var z := (-1.0 if wheel < 2 else 1.0) + along
            fx.stamp_contact(slot,wheel,Vector3(x,0.05,z),Vector2(0.25,0.968),
                0.75,0.72,16.5,source)

func run() -> void:
    # The visual fixture owns no soundtrack. Release the looping decoder before
    # the short rendered run, leaving the audio thread time to finish playback.
    var music := root.get_node_or_null("Music")
    if music != null:
        var player: AudioStreamPlayer = music.get("player")
        if player != null:
            player.stop()
            player.stream = null
    fx = FX.new()
    root.add_child(fx)
    var camera := Camera3D.new()
    root.add_child(camera)
    camera.position = Vector3(3.7,4.5,15.0)
    camera.look_at(Vector3(2.4,0.2,5.3),Vector3.UP)
    camera.current = true
    var light := DirectionalLight3D.new()
    root.add_child(light)
    light.rotation = Vector3(-0.9,0.8,0.0)
    fx.setup(Roofs.new(),1)
    fx.flakes.hide()
    fx.stamp_contact(0,0,Vector3.ZERO,Vector2.DOWN,0.0,0.9,15.0)
    check(fx.contact_batches.is_empty(),"clean asphalt allocated a spray pool")
    schedule(0,15)
    fx.powder_clock(1.55)
    var expected := fx.contact_stats()
    for key in ["active_fine","active_clumps","active_ground"]:
        check(expected[key] > 0,"missing active "+key)
    check(expected.sources == 1 and expected.submitted_instances == 192,"LOW draw budget")
    schedule(14,15)
    check(fx.contact_stats() == expected,"duplicate deliveries emitted a second burst")
    fx.set_contact_visible(false)
    check(fx.contact_stats().active == 0,"visibility gate")
    fx.set_contact_visible(true)
    var directory := OS.get_environment("SPRAY_PIXELS")
    var first: Image
    if not directory.is_empty() and DisplayServer.get_name() != "headless":
        DirAccess.make_dir_recursive_absolute(directory)
        for i in 4:
            await RenderingServer.frame_post_draw
        first = root.get_texture().get_image()
        first.save_png(directory.path_join("spray-contacts.png"))
        var metrics := await Meter.measure(fx,camera)
        print("SPRAY_METER ",JSON.stringify(metrics))
        check(metrics.valid and metrics.mask.covered_pixels > 0 and metrics.quads.fragment_sum > metrics.mask.fragment_sum,"rendered overdraw calibration and visible spray")
    fx.powder_clock(32.0)
    check(fx.contact_stats().active == 0,"expired particles reappeared after clock wrap")
    fx.clear_spray()
    schedule(0,15)
    fx.powder_clock(1.55)
    check(fx.contact_stats() == expected,"rewinding failed to reproduce birth window")
    if first != null:
        for i in 3:
            await RenderingServer.frame_post_draw
        check(root.get_texture().get_image().get_data() == first.get_data(),"native output differs after seek")
    schedule(0,15,1)
    fx.powder_clock(1.55)
    check(fx.contact_stats().active == 2*expected.active and fx.contact_stats().sources == 2,"peer wake overwrote local pool")
    fx.weather(Vector3.ZERO,0.0,4)
    schedule(16,40)
    fx.powder_clock(4.05)
    var ultra := fx.contact_stats()
    check(ultra.pool_instances == 768 and ultra.active > expected.active,"ULTRA/dual-car pool cap")
    print("SPRAY_COUNTS low=",JSON.stringify(expected)," ultra_after_partner_expired=",JSON.stringify(ultra))
    if failures == 0:
        print("PASS: snow contact spray histories, lifetimes, stable replay and bounded two-car budgets")
    quit(int(failures != 0))
