extends RefCounted
## Subcell shape of the swept contact. Depth and displaced mass are sampled
## from SnowMap. This derived field carries neither grip nor collision state.
const N := 400
const PITCH := 16.0 / N
const SIDE := N + 2 # identical world samples on both sides of each page
const BYTES := SIDE * SIDE * 2
const MAX_RAW := 64 * 1024 * 1024

static func stamp(map, start: Vector2, finish: Vector2, ya: float, yb: float,
        width: float, across: Vector2, bias: float, removed: float) -> void:
    var path := finish-start
    var inv_length := 1.0 / maxf(path.length_squared(), 0.000001)
    var reach := width + 0.145
    var lo := (start.min(finish)-Vector2.ONE*reach)/PITCH
    var hi := (start.max(finish)+Vector2.ONE*reach)/PITCH
    var first := Vector2i((lo/float(N)-Vector2.ONE/N).floor())
    var last := Vector2i((hi/float(N)+Vector2.ONE/N).floor())
    for tz in range(first.y,last.y+1):
        for tx in range(first.x,last.x+1):
            var origin := Vector2i(tx*N,tz*N)
            var last_key := Vector3i(2147483647,0,0)
            var page
            for z in range(maxi(origin.y-1,floori(lo.y)),mini(origin.y+N,ceili(hi.y))+1):
                for x in range(maxi(origin.x-1,floori(lo.x)),mini(origin.x+N,ceili(hi.x))+1):
                    var delta := (Vector2(x,z)+Vector2(0.5,0.5))*PITCH-start
                    var t := clampf(delta.dot(path)*inv_length,0.0,1.0)
                    var radial := delta-path*t
                    var d := radial.length()
                    if d > reach:
                        continue
                    var cut := 1.0-smoothstep(0.53*width,width+0.02,d)
                    var bank := 1.0-smoothstep(0.0,0.085,absf(d-width-0.048))
                    bank *= (bias if radial.dot(across)>0.0 else 1.0-bias)*1.6
                    var key := Vector3i(tx,floori(lerpf(ya,yb,t)/map.LAYER_HEIGHT),tz)
                    if key != last_key:
                        page = map.detail_page(key)
                        last_key = key
                    if page == null:
                        continue
                    var index := ((z-origin.y+1)*SIDE+x-origin.x+1)*2
                    page.profile[index] = maxi(page.profile[index],roundi(cut*255.0))
                    # Contact passing over a previous bank flattens its crest.
                    var old: int = page.profile[index+1]
                    page.profile[index+1] = clampi(roundi(maxf(old*(1.0-cut),255.0*bank*sqrt(removed))),0,255)
