extends RefCounted
class_name NitroPlayerProgress
## Local history groups each track's runs by scoring mode. Track files enrich
## the history with current names and drive actions; missing files never erase
## completed runs. Stars remain the recorded awards from standard races only.
const RESULTS = preload("res://scripts/ui/race_results.gd")

## JSON avoids collisions between arbitrary imported ids and mode separators.
static func group_key(track_id: String, mode: String = "standard") -> String:
    return JSON.stringify([track_id,RESULTS.normalize_mode(mode)])

## known: [{id, name, path, mode, trashed}]; old entries without mode are standard.
## Returns every completed local group, most recently driven first:
## [{id, mode, group_key, name, path, trashed, best_seconds, best_points, best_stars, runs, last}].
static func rows(known: Array) -> Array:
    var catalog: Dictionary = {}
    for t in known:
        if not t is Dictionary:
            continue
        var track: Dictionary = t
        var id: String = str(track.get("id",""))
        if id != "":
            var key := group_key(id,str(track.get("mode","standard")))
            if not catalog.has(key) or str(track.get("path","")) != "":
                catalog[key] = track
    var groups: Dictionary = {}
    for r in RESULTS.read_runs():
        if not (r is Dictionary):
            continue
        var run: Dictionary = r
        var id: String = str(run.get("track_id",""))
        var seconds: float = float(run.get("seconds",0.0))
        if id == "" or not is_finite(seconds) or seconds <= 0.0:
            continue
        var mode: String = RESULTS.normalize_mode(str(run.get("mode","standard")))
        var key := group_key(id,mode)
        if not groups.has(key):
            groups[key] = {"id":id,"mode":mode,"group_key":key,"name":"",
                "best_seconds":INF,"best_points":0,"best_stars":0,"runs":0,"last":""}
        var acc: Dictionary = groups[key]
        acc["best_seconds"] = minf(float(acc["best_seconds"]),seconds)
        acc["best_points"] = maxi(int(acc["best_points"]),int(run.get("score",0)))
        if mode == "standard":
            acc["best_stars"] = maxi(int(acc["best_stars"]),int(run.get("stars",0)))
        acc["runs"] = int(acc["runs"])+1
        var stamp: String = str(run.get("date",""))
        var snapshot_name: String = str(run.get("track_name","")).strip_edges()
        if snapshot_name != "" and (stamp >= str(acc["last"]) or str(acc["name"]) == ""):
            acc["name"] = snapshot_name
        if stamp > str(acc["last"]):
            acc["last"] = stamp
    var out: Array = []
    for key in groups:
        var row: Dictionary = (groups[key] as Dictionary).duplicate()
        var track: Dictionary = catalog.get(key,{})
        var current_name: String = str(track.get("name","")).strip_edges()
        if current_name != "":
            row["name"] = current_name
        elif str(row["name"]) == "":
            row["name"] = str(row["id"])
        row["path"] = str(track.get("path",""))
        row["trashed"] = bool(track.get("trashed",false))
        out.append(row)
    out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        return str(a["last"]) > str(b["last"]) if a["last"] != b["last"] else str(a["group_key"]) < str(b["group_key"]))
    return out

## Total stars collected = the best stars of every driven track, summed.
static func total_stars(rows_in: Array) -> int:
    var total: int = 0
    for r in rows_in:
        var row: Dictionary = r
        if RESULTS.normalize_mode(str(row.get("mode","standard"))) == "standard":
            total += int(row.get("best_stars",0))
    return total

## "★★☆" for 0..3 stars.
static func star_text(stars: int) -> String:
    return "★".repeat(clampi(stars,0,3))+"☆".repeat(3-clampi(stars,0,3))
