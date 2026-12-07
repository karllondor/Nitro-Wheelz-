extends Node3D
const Take = preload("replay_take.gd")
const Ribbons = preload("res://scripts/race/tyre_mark_ribbons.gd")
const PUFF_LIFE := 0.9
const PUFF_INTERVAL := 0.09
var ribbons := Ribbons.new()
var puffs: Array[MeshInstance3D] = []
const WinterFX = preload("res://scripts/winter/winter_fx.gd")
var snow: WinterFX
var lighting
var mark_cursor := 0
var track: NitroDriftTrack
var take: Take

func setup(road: NitroDriftTrack, data: Take, race_lighting = null) -> void:
    track = road
    take = data
    add_child(ribbons)
    lighting = race_lighting
    if lighting != null and lighting.winter != null:
        ribbons.snow_tracks = true
        if track is NitroParkTrack:
            ribbons.cache_park_surface(track)
        snow = WinterFX.new()
        add_child(snow)
        snow.setup(lighting.winter,lighting.snow_quality())
        return
    var ramp := Gradient.new()
    ramp.colors = PackedColorArray([Color(1,1,1,0.40),Color(1,1,1,0)])
    var texture := GradientTexture2D.new()
    texture.gradient = ramp
    texture.fill = GradientTexture2D.FILL_RADIAL
    texture.fill_from = Vector2(0.5,0.5)
    texture.fill_to = Vector2(0.5,1)
    var mesh := QuadMesh.new()
    mesh.size = Vector2.ONE
    for i in 2*ceili(PUFF_LIFE/PUFF_INTERVAL):
        var puff := MeshInstance3D.new()
        puff.mesh = mesh
        var mat := StandardMaterial3D.new()
        mat.albedo_texture = texture
        mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
        mat.billboard_keep_scale = true
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        puff.material_override = mat
        puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        puff.visible = false
        add_child(puff)
        puffs.append(puff)

func display(seconds: float, seek: bool) -> void:
    var end := Take.upper(take.marks, Take.MARK_WIDTH, seconds)
    if seek or end < mark_cursor:
        ribbons.clear_marks()
        mark_cursor = maxi(0,end-Ribbons.PAIRS_PER_CHUNK*Ribbons.MAX_CHUNKS-1)
    while mark_cursor < end:
        var i := mark_cursor*Take.MARK_WIDTH
        if take.marks[i+1] != 0:
            ribbons.break_stroke()
        var segment := clampi(int(take.marks[i+2]),0,track.centerline.size()-1)
        ribbons.sample_pair(track,track is NitroParkTrack,segment,Vector2(take.marks[i+3],take.marks[i+4]),
            Vector2(take.marks[i+5],take.marks[i+6]))
        mark_cursor += 1
    if snow != null:
        var slot := floori((seconds+0.000001)*WinterFX.HZ)
        var first := snow.previous_slot+1
        if seek or slot < snow.previous_slot or slot-first >= WinterFX.HISTORY:
            snow.clear_spray()
            first = maxi(0,slot-WinterFX.HISTORY+1)
        for i in range(first,slot+1):
            var row := take.sample(float(i)/WinterFX.HZ)
            var intensity := float((int(row[Take.FLAGS]) >> Take.POWDER_SHIFT) & 255)/255.0
            var pose := Transform3D(Basis(Take.rotation_of(row)),Take.position_of(row))
            snow.stamp(i,pose,intensity,row[Take.DRIFT])
        snow.powder_clock(seconds)
        snow.weather(Take.position_of(take.sample(seconds)),seconds+float(take.meta.get("snow_phase",0.0)),lighting.snow_quality())
        return
    var newest := floori(seconds/PUFF_INTERVAL)
    for pair in puffs.size()/2:
        var born := (newest-pair)*PUFF_INTERVAL
        var row := take.sample(born) if born >= 0 else PackedFloat32Array()
        var smoking := not row.is_empty() and (int(row[Take.FLAGS]) & Take.SMOKE) != 0
        var life := clampf((seconds-born)/PUFF_LIFE,0.0,1.0)
        for side in 2:
            var puff := puffs[pair*2+side]
            puff.visible = smoking
            if smoking:
                var at := Vector3(-0.9 if side==0 else 0.9,0.25,1.4)
                puff.position = Take.position_of(row)+Take.rotation_of(row)*at+Vector3.UP*life*1.15
                puff.scale = Vector3.ONE*(0.28+life*1.35)
                puff.material_override.albedo_color = Color(0.72,0.73,0.75,0.6*(1.0-life))
