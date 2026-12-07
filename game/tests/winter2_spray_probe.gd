extends RefCounted
## Matched live-render A/B for the three deformation spray layers. The caller
## freezes race processing and positions the real game camera before entry.
## No readback or diagnostic viewport is attached to the game outside this test.
static func compare(race, camera: Camera3D, batch_frames := 8) -> Dictionary:
    var fx = race.winter_fx
    var baseline: Image
    var plume: Image
    var control: Image
    var intervals := {"off":PackedFloat64Array(),"on":PackedFloat64Array()}
    var draws := {}
    var stats: Dictionary = fx.contact_stats()
    # ABBA limits timing bias from warm-up or a progressively busier host.
    for idx in 4:
        var visible := idx == 1 or idx == 2
        var label := "on" if visible else "off"
        fx.set_contact_visible(visible)
        for warm in 4:
            await RenderingServer.frame_post_draw
        RenderingServer.force_sync()
        for frame in batch_frames:
            var start := Time.get_ticks_usec()
            await RenderingServer.frame_post_draw
            RenderingServer.force_sync()
            intervals[label].append(float(Time.get_ticks_usec()-start)/1000.0)
        draws[label] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
        if idx == 0:
            baseline = camera.get_viewport().get_texture().get_image()
        elif idx == 1:
            plume = camera.get_viewport().get_texture().get_image()
        elif idx == 3:
            control = camera.get_viewport().get_texture().get_image()
    fx.set_contact_visible(true)
    var result := {"stats":stats,"order":"off/on/on/off","draw_calls":draws,
        "pixel_ab":_changed_pixels(baseline,plume,control),"frame_intervals":{}}
    for key: String in intervals:
        var values: PackedFloat64Array = intervals[key]
        var ordered := values.duplicate()
        ordered.sort()
        var elapsed := 0.0
        for value in values:
            elapsed += value
        var n := ordered.size()
        result.frame_intervals[key] = {"samples_ms":Array(values),"median_ms":(ordered[(n-1)/2]+ordered[n/2])/2.0,
            "p95_ms":ordered[ceili(n*0.95)-1],"fps_over_interval":1000*n/maxf(elapsed,0.001)}
    var meter = load("res://tests/snow_spray_meter.gd")
    if meter != null:
        result["overdraw"] = await meter.measure(fx,camera)
    return result

static func _changed_pixels(before: Image, plume: Image, after: Image) -> Dictionary:
    before.convert(Image.FORMAT_RGBA8)
    plume.convert(Image.FORMAT_RGBA8)
    after.convert(Image.FORMAT_RGBA8)
    var a := before.get_data()
    var b := plume.get_data()
    var c := after.get_data()
    var stable := 0
    var affected := 0
    # Reject pixels with moving scenery, animated sky or particles in the two
    # hidden controls. Compare only pixels stable within 2 RGB code values.
    for idx in range(0,a.size(),4):
        if maxi(abs(a[idx]-c[idx]),maxi(abs(a[idx+1]-c[idx+1]),abs(a[idx+2]-c[idx+2]))) > 2:
            continue
        stable += 1
        if maxi(abs(a[idx]-b[idx]),maxi(abs(a[idx+1]-b[idx+1]),abs(a[idx+2]-b[idx+2]))) >= 3:
            affected += 1
    return {"image_size_px":[before.get_width(),before.get_height()],
        "frame_pixels":before.get_width()*before.get_height(),"stable_pixels":stable,
        "changed_stable_pixels":affected,"threshold_rgb_steps":3}
