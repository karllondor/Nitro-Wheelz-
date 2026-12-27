extends SceneTree
## Script CPU inside the HUD root callbacks. The separate full-race probe measures frame and rendering cost.
class TimedHUD extends NitroRaceHUD:
    var update_times: Array[int] = []
    var draw_times: Array[int] = []
    func _process(dt: float) -> void:
        var start := Time.get_ticks_usec()
        super._process(dt)
        update_times.append(Time.get_ticks_usec()-start)
    func _draw() -> void:
        var start := Time.get_ticks_usec()
        super._draw()
        draw_times.append(Time.get_ticks_usec()-start)

func _initialize() -> void:
    call_deferred("measure")

func quantiles(samples: Array[int]) -> Dictionary:
    samples.sort()
    var n := samples.size()
    return {"samples":n,"p50_us":samples[ceili(n*0.50)-1],"p95_us":samples[ceili(n*0.95)-1]}

func measure() -> void:
    var hud := TimedHUD.new()
    root.add_child(hud)
    hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.mode = "CHASE"
    hud.star_tiers.assign([1000,3000,6000])
    var points := PackedVector2Array()
    for i in 128:
        points.append(Vector2(cos(i*TAU/128.0)*100,sin(i*TAU/128.0)*40))
    hud.track_points = points
    hud.drift_score = 600
    hud.combo = 1.25
    hud.drift_degrees = 32
    for i in 115:
        hud.speed = 60+i*0.2
        hud.race_time = i/60.0
        hud.track_progress = i/115.0
        await process_frame
        if i == 23:
            hud.draw_times.clear()
            hud.update_times.clear()
    print("HUD CPU ",JSON.stringify({"root_update":quantiles(hud.update_times),"root_draw":quantiles(hud.draw_times)}))
    hud.queue_free()
    await process_frame
    quit(0)
