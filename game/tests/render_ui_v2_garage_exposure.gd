extends SceneTree
## UI/UX 2.0 (v0.1.65 Task 01, owner polish 2026-12-01) evidence tool — NOT part of run_godot_checks.sh, needs a display.
## Saves the garage's live 3D preview (its own SubViewport, the studio light of garage.gd) for every paint, so the
## overexposure fix can be measured (clipped / near-white share of car pixels) before and after:
##   XDG_DATA_HOME=$(mktemp -d) OUT=/some/dir TAG=after xvfb-run -a -s "-screen 0 1920x1080x24" godot --path game \
##       --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/render_ui_v2_garage_exposure.gd
const GARAGE = preload("res://scenes/garage.tscn")
func _initialize(): call_deferred("_run")
func _run():
    root.size = Vector2i(1920,1080)
    for i in 3: await process_frame
    var g: Control = GARAGE.instantiate()
    g.set("navigate_enabled", false)
    root.add_child(g)
    for v in ["red","white","blue","e30","flame"]:
        g.call("_choose", v)
        for i in 30: await process_frame
        await RenderingServer.frame_post_draw
        var img: Image = (g.get("preview") as SubViewport).get_texture().get_image()
        img.save_png(OS.get_environment("OUT") + "/" + OS.get_environment("TAG") + "_" + v + ".png")
        var bg: Color = (g.get("studio_env") as Environment).background_color
        print("SHOT ", v, " bg ", bg.to_html(false), " size ", img.get_size())
    quit()
