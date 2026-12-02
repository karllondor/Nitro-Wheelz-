extends SceneTree
## Run with a renderer. Probe the final framebuffer, including the pedal backing plate.
const Touch = preload("res://scripts/ui/race_touch.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
var failures: Array[String] = []
var probes := 0

func _initialize() -> void:
    call_deferred("run")

func probe(frame: Image, at: Vector2, background: Color, open: bool, part: String) -> void:
    var pixel := Vector2i((root.get_final_transform()*at).round())
    var colour := frame.get_pixelv(pixel)
    var same := colour.to_rgba32() == background.to_rgba32()
    probes += 1
    if same != open:
        failures.append("%s at %s should %s the background" % [part,pixel,"match" if open else "cover"])

func run() -> void:
    Style.profile_override = "mobile"
    root.size = Vector2i(720,1280)
    var backdrop := ColorRect.new()
    root.add_child(backdrop)
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var touch := Touch.new()
    root.add_child(touch)
    touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    await process_frame
    var g := touch._layout()
    for pressed: bool in [false,true]:
        if pressed:
            var finger := 0
            for key in ["drift","brake","gas"]:
                var event := InputEventScreenTouch.new()
                event.index = finger
                event.position = Rect2(g[key]).get_center()
                event.pressed = true
                root.push_input(event,true)
                finger += 1
            for tick in 60:
                await process_frame
            if touch.handbrake != 1 or touch.brake != 1 or touch.gas_press < 0.99:
                failures.append("three-finger press did not settle")
        for tint: Color in [Color("#a52635"),Color("#19cebb")]:
            backdrop.color = tint
            await process_frame
            await RenderingServer.frame_post_draw
            var frame := root.get_texture().get_image()
            var background := frame.get_pixel(0,0)
            if background.to_rgba32() != tint.to_rgba32():
                failures.append("background did not switch to "+tint.to_html())
            var drift := Rect2(g.drift)
            var grip_end := 0.386+(0.06 if pressed else 0.0)
            for y in [16,44,72,100,128,156]:
                var centre := drift.position+drift.size*Vector2(0.5,lerpf(grip_end,0.705,y/172.0))
                probe(frame,centre,background,true,"shaft hole")
                probe(frame,centre+Vector2(drift.size.x*0.072,0),background,false,"steel")
            probe(frame,drift.position+drift.size*Vector2(0.5,0.995),background,true,"under housing")
            probe(frame,drift.position+drift.size*Vector2(0.10,0.86),background,false,"full-width base")
            var gas_face: Rect2 = Touch.gas_visual(g.gas,g.gas_shape,touch.gas_press).face_rect
            var brake_face := Touch.pedal_face(g.brake,false,g.brake.size.y*0.025 if pressed else 0.0)
            for gas: bool in [true,false]:
                var face := gas_face if gas else brake_face
                # Check both ends of each diagonal, plus the metal bridges.
                # Same physical stamping on both pedals, scaled to their faces.
                for sample: Vector2 in [Vector2(44,40),Vector2(74,26),Vector2(41,65),Vector2(119,29),
                        Vector2(40,90),Vector2(121,53),Vector2(86,97),Vector2(119,81)]:
                    var point := face.position+face.size*(sample/Vector2(160,220))
                    probe(frame,Style.skew_point(point,face,Touch.PEDAL_SKEW),background,true,"vent")
                for y in [40.0,64.0,85.0]:
                    var point := face.position+face.size*Vector2(75.0/160.0,y/220.0)
                    probe(frame,Style.skew_point(point,face,Touch.PEDAL_SKEW),background,false,"web between vents")
                # The stamped face must reach both sides of its original metal footprint.
                for x in [0.035,0.965]:
                    for y in [0.27,0.52,0.75]:
                        var point := face.position+face.size*Vector2(x,y)
                        probe(frame,Style.skew_point(point,face,Touch.PEDAL_SKEW),background,false,"outer face")
                probe(frame,face.get_center(),background,false,"pedal bridge")
    touch.release_all()
    touch.queue_free()
    backdrop.queue_free()
    await process_frame
    if failures.is_empty():
        print("PASS: %d framebuffer probes across two backgrounds, with all three controls released and held" % probes)
    else:
        printerr("FAIL ",failures)
    quit(0 if failures.is_empty() else 1)
