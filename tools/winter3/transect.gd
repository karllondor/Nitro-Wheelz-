extends SceneTree
## Measure the filtered cut mask from actual wheel stamps at different grid pitches.
const Map = preload("res://scripts/winter/snow_map.gd")
const Side := Map.Profile.SIDE
var images := {}

func cut(p: Vector2) -> float:
    var tile := Vector2i((p/16.0).floor())
    var img: Image = images.get(tile)
    if not img:
        return 0.0
    var uv := ((p/16.0-Vector2(tile))*400.0+Vector2.ONE)/402.0
    var px := (uv*img.get_width()-Vector2.ONE*0.5).clamp(Vector2.ZERO,Vector2.ONE*(img.get_width()-1.0001))
    var lo := Vector2i(px.floor())
    var frac := px-Vector2(lo)
    var a := lerpf(img.get_pixel(lo.x,lo.y).r,img.get_pixel(lo.x+1,lo.y).r,frac.x)
    var b := lerpf(img.get_pixel(lo.x,lo.y+1).r,img.get_pixel(lo.x+1,lo.y+1).r,frac.x)
    return lerpf(a,b,frac.y)

func run(angle: int) -> Array:
    var result := []
    var map := Map.new()
    var t := Vector2(sin(deg_to_rad(angle)),cos(deg_to_rad(angle)))
    var across := Vector2(t.y,-t.x)
    var centre := Vector2(16,8)
    for step in 32:
        var a := centre+t*(step*0.25-4.0)
        var b := a+t*0.25
        map.apply_stamp(PackedInt32Array([roundi(a.x*100),5,roundi(a.y*100),roundi(b.x*100),5,roundi(b.y*100),117,315,160,0,144,angle*100]))
    for pitch in [40,80,125]:
        images.clear()
        var side := roundi(16000.0/pitch)+2
        for key: Vector3i in map.snapshot().chunks:
            var bytes := map.profile_bytes(key)
            if bytes.is_empty():
                continue
            var img := Image.create_from_data(Side,Side,false,Image.FORMAT_RG8,bytes)
            if Side!=side:
                img.resize(side,side,Image.INTERPOLATE_BILINEAR)
            images[Vector2i(key.x,key.z)]=img
        var widths := PackedFloat64Array()
        var edges := PackedFloat64Array()
        for j in 97:
            var mid := centre+t*(float(j)/16.0-3.0)
            var left := 250
            var right := -250
            for dx in range(-250,251,2):
                if cut(mid+across*(dx*0.001))>=0.25:
                    left=mini(left,dx)
                    right=maxi(right,dx)
            widths.append(right-left)
            edges.append(right)
        var mean := 0.0
        for edge in edges:
            mean += edge/edges.size()
        var squared := 0.0
        for edge in edges:
            squared += (edge-mean)*(edge-mean)/edges.size()
        widths.sort()
        result.append({"direction_deg":angle,"pitch_mm":pitch,"sections":widths.size(),"cut_threshold":0.25,
            "width_median_mm":widths[widths.size()/2],"width_min_mm":widths[0],"width_max_mm":widths[-1],
            "right_edge_rms_mm":sqrt(squared)})
    return result

func _initialize() -> void:
    var rows := []
    for angle in [0,30,45]:
        rows.append_array(run(angle))
    var f := FileAccess.open(OS.get_environment("OUT_JSON"),FileAccess.WRITE)
    f.store_string(JSON.stringify(rows,"  "))
    print("PASS: 873 transects sampled from actual swept wheel masks")
    quit()
