extends RefCounted
class_name NitroEventZoneBridge
## NITRO TRACK INTELLIGENCE 1.0 · Phase A (#158): READ-ONLY adapter that expresses the zones of the
## EXISTING event layout (event_layout.gd, #29: INIT / OUTSIDE / CLIP / FLICK, arc metres a..b,
## lateral target d with right positive, band width) in contract terms: which of the five lateral
## bands Z1..Z5 each judged strip covers, station by station. It never generates, moves or scores a
## zone; event_layout.gd / event_judge.gd / event_paint.gd remain the only source of event rules.
## Phase B builds on this mapping; it is not a competing zone generator.

## Map an event layout ({"zones": [...]} as produced by event_layout.gd for the SAME source in its
## authored direction) onto the geometry. Returns one record per zone.
static func map_layout(g, layout: Dictionary) -> Array[Dictionary]:
    var out: Array[Dictionary] = []
    if g == null or g.direction != 1:
        # Event layouts are generated in the authored direction only (event_layout.gd).
        return out
    for z in layout.get("zones", []):
        out.append(map_zone(g, z))
    return out

static func map_zone(g, z: Dictionary) -> Dictionary:
    var a := float(z.a)
    var b := float(z.b)
    var d := float(z.d)
    var band := float(z.band)
    var lo := d - band * 0.5
    var hi := d + band * 0.5
    var zmin := 99
    var zmax := -1
    var outside_legal := 0
    var samples := 0
    var s := a
    while s <= b + 1.0e-6:
        var k: int = g.index_of_s(s)
        var zl: int = g.zone_of(k, lo)
        var zh: int = g.zone_of(k, hi)
        zmin = mini(zmin, zl)
        zmax = maxi(zmax, zh)
        if zl == 0 or zh == g.ZONE_COUNT + 1:
            outside_legal += 1
        samples += 1
        s += maxf(g.step, 0.25)
    var mid: int = g.index_of_s((a + b) * 0.5)
    var side := "centre" if absf(d) < 1.0e-3 else ("right" if d > 0.0 else "left")
    return {"id": str(z.id), "kind": str(z.kind), "a": snappedf(a, 0.01), "b": snappedf(b, 0.01),
        "d": snappedf(d, 0.001), "band": snappedf(band, 0.001), "turn": int(z.turn), "side": side,
        "zone_first": zmin, "zone_last": zmax, "zone_mid_first": g.zone_of(mid, lo), "zone_mid_last": g.zone_of(mid, hi),
        "u_mid": snappedf(g.u_of(mid, d), 0.001), "stations": samples, "stations_beyond_legal": outside_legal}

## Canonical SHA-256 of an event layout (zones + warnings + version + mode), for golden regression.
static func layout_hash(layout: Dictionary) -> String:
    var zones: Array = []
    for z in layout.get("zones", []):
        zones.append([str(z.id), str(z.kind), snappedf(float(z.a), 0.0001), snappedf(float(z.b), 0.0001),
            snappedf(float(z.d), 0.0001), snappedf(float(z.band), 0.0001), int(z.turn), snappedf(float(z.pace), 0.0001)])
    var doc := {"zones": zones, "warnings": Array(layout.get("warnings", [])), "version": layout.get("version", 0),
        "mode": layout.get("mode", "")}
    return JSON.stringify(doc, "", true, true).sha256_text()
