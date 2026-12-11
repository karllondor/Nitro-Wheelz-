extends RefCounted
class_name NitroTrackCursor
## NITRO TRACK INTELLIGENCE 1.0 · Phase A (#158): continuity-preserving projection of a moving
## point onto one NitroTrackGeometry. After a cold acquisition the station may only move by the
## distance actually travelled (+ margin), so the projection can never jump to a parallel road, the
## other strand of a figure-eight crossing or another layer of a bridge / tunnel crossing.
## Same principle as layered_route.gd resolve(previous, travel_m) and NitroProRoute.locate(hint).
## Read-only: it never moves a car.

var geometry
var acquired := false
var s := 0.0
var last: Dictionary = {}
var lost := false
## Diagnostics: cold acquisitions that were ambiguous (crossing), and rejected jumps.
var ambiguous_acquisitions := 0

func _init(g) -> void:
    geometry = g

## Cold acquisition. When the point lies on two strands (crossing), prefer the strand whose tangent
## matches heading_hint (travel direction, planar) if given; otherwise the nearest candidate.
func acquire(p: Vector3, heading_hint := Vector2.ZERO) -> Dictionary:
    var res: Dictionary = geometry.project_global(p)
    if not bool(res.get("valid", false)):
        acquired = false
        lost = true
        return res
    if bool(res.ambiguous):
        ambiguous_acquisitions += 1
        if heading_hint != Vector2.ZERO:
            var best_dot := -INF
            for c in res.candidates:
                var k: int = geometry.index_of_s(float(c.s))
                var d: float = geometry.tangent(k).dot(heading_hint.normalized())
                if d > best_dot:
                    best_dot = d
                    var near: Dictionary = geometry.project_near(p, float(c.s), 2.0)
                    if bool(near.get("valid", false)):
                        res = near
                        res["ambiguous"] = true
    acquired = true
    lost = false
    s = float(res.s)
    last = res
    return res

## Continuous update: travel_m = distance the point may have moved since the last update.
func update(p: Vector3, travel_m: float) -> Dictionary:
    if not acquired:
        return acquire(p)
    var res: Dictionary = geometry.project_near(p, s, maxf(travel_m, 0.0) + 1.5)
    if not bool(res.get("valid", false)):
        lost = true
        return res
    lost = false
    s = float(res.s)
    last = res
    return res
