extends SceneTree
## Live viewport metrics and scoring presentation. NEGATIVE=clip|semantic must exit 1.
const Style = preload("res://scripts/ui/hud_style.gd")
const Tokens = preload("res://scripts/ui/v2/nw_tokens.gd")
const HUD = preload("res://scripts/ui/race_hud.gd")
const Touch = preload("res://scripts/ui/race_touch.gd")
const Palette = preload("res://scripts/ui/scoring_palette.gd")
var failures: Array[String] = []
var negative := OS.get_environment("NEGATIVE")

func _initialize() -> void:
    call_deferred("run")

func verify(condition: bool, message: String) -> void:
    if not condition and not failures.has(message):
        failures.append(message)

func run() -> void:
    var hud := HUD.new()
    var touch := Touch.new()
    root.add_child(hud)
    touch.hide()
    root.add_child(touch)
    for profile in ["pc","web","mobile"]:
        Style.profile_override = profile
        var sizes := [Vector2i(800,600),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3440,1440)]
        if profile == "mobile":
            sizes = [Vector2i(720,1280),Vector2i(1080,1920),Vector2i(1080,2160),Vector2i(1080,2400),Vector2i(1440,3200)]
        Tokens.simulated_insets = Vector4(10,56,10,42) if profile == "mobile" else Vector4.ZERO
        for window: Vector2i in sizes:
            root.size = window
            await process_frame
            touch.visible = profile == "mobile"
            var m := hud._instrument_layout()
            var safe := Style.safe_play_rect(root)
            var regions := ["header","map_panel","score","speed"]
            if profile == "mobile":
                verify(m.name.end.y <= m.lap.position.y and m.name.position.x == m.lap.position.x and m.name.end.x < m.lap_time.position.x and m.lap_time.end.x < m.bank_panel.position.x,"track above lap, timer before points")
                for slot in ["lap","name","bank_panel","stars","lap_time","total","progress"]:
                    verify(Rect2(m.header).encloses(m[slot]),"portrait stat outside shared strip: "+slot)
                verify(Rect2(m.header_glass).is_equal_approx(Rect2(0,0,root.get_visible_rect().size.x,m.header.end.y)),"full-width square header")
                verify(is_equal_approx(m.header.size.y,safe.size.x*0.165*0.90),"compact strip height")
                var original := Style.metrics(root.get_visible_rect().size,"mobile")
                var space_right: float = safe.end.x-safe.size.x*0.013-m.score.end.x-safe.size.x*0.009
                var previous_radius := minf(original.gauge_radius,space_right*0.5)
                verify(is_equal_approx(m.gauge_radius,previous_radius*0.85),"compact analog dial radius")
                var lap_bar: Rect2 = m.progress
                verify(is_equal_approx(lap_bar.position.x,safe.position.x) and is_equal_approx(lap_bar.end.x,safe.end.x),"full-width lap progress")
                verify(lap_bar.size.y >= m.header.size.y*0.05 and lap_bar.position.y > m.bank_bar.end.y,"lap and bank bar separation")
                verify(m.total.end.y <= m.stars.position.y and m.stars.end.y <= m.bank_bar.position.y,"bank header collisions")
                if OS.get_cmdline_user_args().has("--digital-meter"):
                    var meter: Rect2 = m.digital_meter
                    var old_y: float = m.coach_dial_centre.y-safe.size.x*0.067
                    verify(meter.position.y > old_y,"digital meter must be lower")
                    verify(is_equal_approx(hud._digital_angle_rect(meter).size.x,safe.size.x*0.22),"preserve angle text width")
                    verify(Rect2(m.speed) == Rect2(m.digital_meter) and is_equal_approx(m.speed.size.x,safe.size.x*0.35) and is_equal_approx(m.speed.size.y,safe.size.x*0.134) and is_equal_approx(m.speed.position.x,safe.position.x),"digital strip dimensions and safe left edge")
                else:
                    verify(m.speed.position.y >= m.camera.end.y and m.speed.position.x > m.score.end.x,"upper-right dial")
                verify(Rect2(m.score).position.y < Rect2(m.pause).end.y,"chain unnecessarily pushed down")
            else:
                verify(is_equal_approx(m.progress.size.y/m.unit,5.0 if profile == "pc" else 2.0),"lap progress thickness: "+profile)
                regions.append("bank_panel")
            if profile != "pc":
                regions.append_array(["camera","pause"])
                for action in ["camera","pause"]:
                    verify(Rect2(m[action]).position.y >= Rect2(m.bank_panel).end.y, profile+" "+action+" above score")
            else:
                verify(is_equal_approx(Rect2(m.map).get_center().y,Rect2(m.speed).get_center().y),"PC instrument centres")
                verify(m.camera == Rect2() and m.pause == Rect2(),"PC action space")
            for i in regions.size():
                var r: Rect2 = m[regions[i]]
                if negative == "clip" and regions[i] == "header":
                    r.position.x = safe.position.x-4
                verify(safe.grow(0.05).encloses(r), "%s %s clipped %s" % [profile,window,regions[i]])
                for j in range(i):
                    verify(not r.intersects(m[regions[j]]), "%s %s overlapping %s / %s" % [profile,window,regions[i],regions[j]])
            if profile == "mobile":
                var g := touch._layout()
                for key in ["pause","camera"]:
                    verify(m[key] == g[key] and touch._zone_at(g[key].get_center()) == key, "button hit/draw "+key)
                var disk := Rect2(g.joystick_center-Vector2.ONE*g.joystick_radius,Vector2.ONE*g.joystick_radius*2)
                verify(safe.encloses(disk) and not disk.intersects(m.speed), "steering space at "+str(window))
                verify(safe.encloses(g.drift), "handbrake clipped at "+str(window))
                for down in [0.0,1.0]:
                    var vis := Touch.gas_visual(g.gas,g.gas_shape,down)
                    for part in ["face","plate"]:
                        for point in vis[part]:
                            verify(safe.has_point(point) and Geometry2D.is_point_in_polygon(point,g.gas_shape), "gas outside safe/active polygon")
                for part in ["drift","brake","gas"]:
                    verify(not Rect2(m.score).intersects(g[part]), "chain over "+part)
    verify(hud._rev_fraction() < 0.0,"missing engine should hide the rev line")
    hud._engine = NitroEngineSynth.new()
    verify(is_equal_approx(hud._rev_levels().y,hud._engine.gear_end_rpm/hud._engine.limit_rpm),"arcade red range follows car profile")
    var idle := hud._rev_fraction()
    for tick in 120:
        hud._engine.set_state(60.0,1.0,0.5,1.0/120.0)
    verify(hud._rev_fraction() > idle and is_equal_approx(hud._rev_fraction(),hud._engine.rpm/hud._engine.limit_rpm),"arcade engine rev line")
    hud._vehicle = NitroDriveModel.new()
    hud._vehicle.apply_real_power({})
    var real := hud._vehicle.real
    verify(is_equal_approx(hud._rev_fraction(),real.rpm_at(0.0)/real.limit_rpm),"diagnostic drivetrain overrides sound revs")
    verify(is_equal_approx(hud._rev_levels().y,real.shift_up_rpm/real.limit_rpm),"drivetrain red range follows shift point")
    hud._vehicle = null
    hud._engine = null
    verify(hud._portrait_bank_event().is_empty(),"confirmation before a bank")
    hud.score_events.assign([{"text":"BANKED  +12","age":0.3},{"text":"TRANSITION  +0.25x","age":0.1}])
    verify(hud._portrait_bank_event().get("text") == "BANKED  +12","confirmed bank lost behind bonus")
    hud.score_events.append({"text":"WALL!  CHAIN LOST","age":0})
    verify(hud._portrait_bank_event().is_empty(),"stale confirmation after loss")
    hud.score_events.clear()
    var safe_area := Rect2(0,48,720,1200)
    var notch := Rect2(315,0,90,48)
    var screen := Vector2(720,1280)
    var cutout_layout := Style.metrics(screen,"mobile")
    Style._portrait_instruments(cutout_layout,safe_area,screen,[notch])
    for slot in ["lap","name","total","stars","lap_time"]:
        verify(not Rect2(cutout_layout[slot]).intersects(notch),"text under central punch hole: "+slot)
    verify(Rect2(cutout_layout.name).position.y < 20 and Rect2(cutout_layout.total).position.y < 20,"side columns not raised around punch hole")
    var fallback := Style.metrics(screen,"mobile")
    Style._portrait_instruments(fallback,safe_area,screen)
    verify(Rect2(fallback.header).position.y>=safe_area.position.y,"uniform status band invaded")
    hud.star_tiers.assign([100,400,900])
    verify(hud.shows_local_targets(),"solo threshold bar missing")
    for pair in [[1000,"1k"],[10000,"10k"],[100000,"100k"],[1000000,"1m"],[24750,"24.75k"]]:
        verify(HUD.tier_label(pair[0])==pair[1],"abbreviated target "+str(pair))
    hud.park_mode = true
    verify(not hud.shows_local_targets(),"Park local target")
    hud.park_mode = false
    hud.event_cue = "LOCAL MULTIPLAYER"
    verify(not hud.shows_local_targets(),"LAN solo target")
    for accent in Style.ACCENT_ORDER:
        Style.set_accent(accent)
        for pair in [["BANKED  +100",Palette.GOLD],["TRANSITION  +0.25x",Palette.VIOLET],["WALL!  CHAIN LOST",Palette.RED],["GO",Palette.WHITE]]:
            var colour := hud.callout_color({"text":pair[0]})
            if negative == "semantic" and pair[0].begins_with("TRANSITION"):
                colour = Palette.RED
            verify(colour == pair[1], "wrong scoring colour: "+str(pair[0]))
            verify(Palette.contrast_ratio(colour,Color.WHITE.lerp(Color.BLACK,HUD.CALLOUT_OUTLINE_ALPHA)) >= 4.5,"callout contrast")
    hud.closed_loop = false
    hud.track_points = PackedVector2Array([Vector2.ZERO,Vector2(0,10),Vector2(10,0)])
    var bounds := Rect2(0,0,100,100)
    hud._rebuild_outline(bounds)
    verify(hud._outline_cache[0] != hud._outline_cache[-1] and hud.point_at_progress(1) == Vector2(10,0),"open route closure")
    hud.track_points = PackedVector2Array([Vector2.ZERO,Vector2(0,20),Vector2(10,0)])
    verify(hud._outline_cache.is_empty() and hud.point_at_progress(0.5).y > 16,"route replacement left stale geometry")
    hud.queue_free()
    touch.queue_free()
    await process_frame
    for error in failures:
        printerr("FAIL: ",error)
    if failures.is_empty():
        print("PASS: 15 live layouts, touch anchors, safe areas, open geometry and banked-only solo targets")
    quit(0 if failures.is_empty() else 1)
