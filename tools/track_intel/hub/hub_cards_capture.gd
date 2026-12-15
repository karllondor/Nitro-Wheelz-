extends SceneTree
## #164 REF LAB 1.5: screenshot of the hub DRIVE page (track cards) as the phone shows it.
## xvfb-run -a -s "-screen 0 1080x2340x24" godot --path game --rendering-driver opengl3 --resolution 1080x2340 \
##   --script <abs>/tools/track_intel/hub/hub_cards_capture.gd -- --out <png> [--crop 0,0,1080,1400]
func _initialize() -> void:
	_run.call_deferred()

func _arg(n: String, fallback := "") -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(n)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _run() -> void:
	change_scene_to_file("res://scenes/labs/nti_ref_lab_hub.tscn")
	await scene_changed
	var hub = current_scene
	for k in 10:
		await process_frame
	hub.show_pack()
	for k in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var crop := _arg("--crop", "")
	if crop != "":
		var c := crop.split(",")
		img = img.get_region(Rect2i(int(c[0]), int(c[1]), int(c[2]), int(c[3])))
	img.save_png(_arg("--out", "user://hub_cards.png"))
	print("SHOT ", _arg("--out", ""))
	quit()
