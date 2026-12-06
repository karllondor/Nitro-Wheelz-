extends RefCounted
class_name NWData
## Read-only adapters from the UI/UX 2.0 screens to the game's EXISTING data (v0.1.65 Task 01). Nothing here writes a
## save, changes a record or invents a value: profile / stars come from driver_profile + player_progress, records from
## race_results (local device runs), car numbers from the car profile JSON with their published / estimate provenance,
## track shapes from the compiled track geometry (track_dna), Park progress from park_progress.
const RESULTS = preload("res://scripts/ui/race_results.gd")
const PROGRESS = preload("res://scripts/player/player_progress.gd")
const PROFILE = preload("res://scripts/player/driver_profile.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const STORE = preload("res://scripts/world/player_track_store.gd")
const DNA = preload("res://scripts/world/track_dna.gd")
const TERRAIN_TRACK = preload("res://scripts/world/terrain/terrain_track.gd")
const PARK_PROGRESS = preload("res://scripts/park/park_progress.gd")
const PARK_TUTORIAL = preload("res://scripts/park/park_tutorial.gd")
const HERO_DIR: String = "res://assets/ui/v2/hero/"

## Built-in circuits (boot.gd TRACKS: [label, path, id]); loaded lazily to avoid a preload cycle with boot.gd.
static func builtin_tracks() -> Array:
    return load("res://scripts/boot.gd").TRACKS

## Every track that can be driven again: built-in circuits + My Tracks (+ trashed ids for records when asked).
static func known_tracks(include_trash: bool = false) -> Array:
    var out: Array = []
    for t in builtin_tracks():
        out.append({"id": str(t[2]), "name": str(t[0]), "path": str(t[1]), "builtin": true,
            "mode": track_mode(str(t[1])), "trashed": false})
    for t2 in STORE.entries():
        out.append({"id": str(t2["id"]), "name": str(t2["name"]).to_upper(), "path": str(t2["path"]), "builtin": false,
            "mode": track_mode(str(t2["path"]),t2["raw"]), "trashed": false})
    if include_trash:
        var known_groups := {}
        for track in out:
            known_groups[PROGRESS.group_key(str(track.id),str(track.mode))] = true
        for entry in STORE.entries(true):
            var mode := track_mode("",entry["raw"])
            var key := PROGRESS.group_key(str(entry.id),mode)
            if not known_groups.has(key):
                out.append({"id": entry.id, "name": str(entry.name).to_upper(), "path": "", "builtin": false,
                    "mode": mode, "trashed": true})
                known_groups[key] = true
    return out

## Match drift_track.build: only a supported terrain world with event_version 1
## activates event scoring. An arbitrary event_mode field on a flat track does not.
static func track_mode(path: String, raw: Dictionary = {}) -> String:
    var data: Dictionary = raw
    if data.is_empty():
        if path == "" or not FileAccess.file_exists(path):
            return "standard"
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
        if not parsed is Dictionary:
            return "standard"
        data = parsed
    if data.get("event_version",0) != 1:
        return "standard"
    var world: Dictionary = TERRAIN_TRACK.world_of(data)
    if world.is_empty():
        return "standard"
    return RESULTS.normalize_mode(str(world.get("event_mode","practice")))

static func driver_name() -> String:
    return PROFILE.get_driver_name()

static func total_stars() -> int:
    return PROGRESS.total_stars(PROGRESS.rows(known_tracks(true)))

## Best local record of a track: {points, seconds, stars, runs}; zeros / INF when never driven. Best points and best time
## can come from DIFFERENT runs (the records table shows that honestly).
static func best(track_id: String, mode: String = "standard") -> Dictionary:
    var out := {"points": 0, "seconds": INF, "stars": 0, "runs": 0}
    for r in RESULTS.track_runs(track_id,mode):
        var run: Dictionary = r
        out.points = maxi(int(out.points), int(run.get("score", 0)))
        out.seconds = minf(float(out.seconds), float(run.get("seconds", INF)))
        out.stars = maxi(int(out.stars), int(run.get("stars", 0)))
        out.runs = int(out.runs) + 1
    return out

## Local top runs of a track, ranked by points then time (race_results.sorted_by_score). Old records without a driver /
## car keep "UNKNOWN" (never guessed).
static func leaderboard(track_id: String, limit: int = 10, mode: String = "standard") -> Array:
    var out: Array = []
    for r in RESULTS.sorted_by_score(track_id,mode):
        var run: Dictionary = r
        out.append({
            "driver": str(run.get("driver", "")) if str(run.get("driver", "")) != "" else "UNKNOWN",
            "car": str(CARS.info(str(run["car"]))["short"]) if run.has("car") and CARS.CARS.has(str(run["car"])) else "UNKNOWN",
            "stars": int(run.get("stars", 0)),
            "seconds": float(run.get("seconds", 0.0)),
            "points": int(run.get("score", 0)),
            "date": RESULTS.short_date(str(run.get("date", ""))),
        })
        if out.size() >= limit:
            break
    return out

static func clock(seconds: float) -> String:
    return RESULTS.clock(seconds) if is_finite(seconds) and seconds > 0.0 else "--:--.---"

static func points(value: int) -> String:
    return RESULTS.points(value)

# ------------------------------------------------------------------ cars

static func car_hero(variant: String) -> Texture2D:
    var path: String = HERO_DIR + "car_%s.png" % CARS.valid(variant)
    return load(path) as Texture2D if ResourceLoader.exists(path) else null

static var _boxes: Dictionary = {}

## The car body's box inside its hero image (fractions; written by tests/render_ui_v2_art.gd). Fallback: the fixed
## camera's typical framing.
static func car_box(variant: String) -> Rect2:
    if _boxes.is_empty():
        var path: String = HERO_DIR + "hero_boxes.json"
        if FileAccess.file_exists(path):
            var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
            if parsed is Dictionary:
                _boxes = parsed
        if _boxes.is_empty():
            _boxes = {"_": true}
    var b: Variant = _boxes.get(CARS.valid(variant), null)
    if b is Array and (b as Array).size() == 4:
        return Rect2(float(b[0]), float(b[1]), float(b[2]) - float(b[0]), float(b[3]) - float(b[1]))
    return Rect2(0.26, 0.32, 0.54, 0.36)

## Small 16:9 crop of the hero for car cards (garage carousel, lobby roster).
static func car_thumb(variant: String) -> Texture2D:
    var path: String = HERO_DIR + "car_%s_thumb.png" % CARS.valid(variant)
    return load(path) as Texture2D if ResourceLoader.exists(path) else car_hero(variant)

## Car facts for the stats panel. Every number names its provenance (profile JSON "source" / ADR-010); nothing derived
## from a mockup. tag: PUBLISHED | ESTIMATE | MEASURED | GAME (the game's own model data).
static func car_stats(variant: String) -> Array:
    var v: String = CARS.valid(variant)
    var info: Dictionary = CARS.info(v)
    var prof: Dictionary = CARS.profile(v)
    var perf: Dictionary = prof.get("performance", {}) if prof.get("performance", {}) is Dictionary else {}
    var out: Array = []
    if perf.has("power_ps"):
        # the RYU-32 is fictional: its power is the owner's build reference, the others are published engine figures
        out.append({"icon": "bolt", "label": "POWER", "value": "%d PS" % int(perf["power_ps"]),
            "tag": "OWNER SPEC" if str(perf.get("source", "")).contains("owner") else "PUBLISHED"})
    if perf.has("mass_kg"):
        out.append({"icon": "weight", "label": "MASS", "value": "%s kg" % _thousands(int(perf["mass_kg"])), "tag": "ESTIMATE"})
    if perf.has("power_to_weight_ps_per_t"):
        out.append({"icon": "stats", "label": "POWER / WEIGHT", "value": "%d PS/t" % int(perf["power_to_weight_ps_per_t"]), "tag": "DERIVED"})
    out.append({"icon": "car", "label": "BODY LENGTH", "value": "%.2f m" % float(info["length"]), "tag": "GAME"})
    out.append({"icon": "route", "label": "WHEELBASE", "value": "%.3f m" % float(info["wheelbase"]), "tag": "GAME"})
    return out

## The provenance line under the stats (profile JSON text, shortened).
static func car_source(variant: String) -> String:
    var prof: Dictionary = CARS.profile(CARS.valid(variant))
    var perf: Dictionary = prof.get("performance", {}) if prof.get("performance", {}) is Dictionary else {}
    var src: String = str(perf.get("source", ""))
    if src == "":
        src = "Power: published engine data. Mass: build estimate (ADR-010). Not dyno or scale data of this build."
    return src

static func _thousands(v: int) -> String:
    return load("res://scripts/ui/v2/nw_tokens.gd").group(v)

# ------------------------------------------------------------------ tracks

static var _geometry: Dictionary = {}

static func invalidate_track(path: String) -> void:
    _geometry.erase(path)

## Compiled centreline of a track file (cached): {ok, points: PackedVector2Array, closed, length}. The same compile the
## race uses, so a card never shows an invented outline.
static func track_geometry(path: String) -> Dictionary:
    var temporary := path.begins_with("user://") and not STORE.owned_path(path)
    if not temporary and _geometry.has(path):
        return _geometry[path]
    var out := {"ok": false, "points": PackedVector2Array(), "closed": true, "length": 0.0}
    if path != "" and FileAccess.file_exists(path):
        var c: Dictionary = DNA.read_track(path)
        if bool(c.get("ok", false)):
            var pts := PackedVector2Array()
            var src: Array = c["centerline"]
            var step: int = maxi(1, src.size() / 110)
            for i in range(0, src.size(), step):
                pts.append(src[i])
            if not bool(c["closed"]) and (src.size() - 1) % step != 0:
                pts.append(src[src.size() - 1])
            out = {"ok": true, "points": pts, "closed": bool(c["closed"]), "length": float(c["length_metres"])}
    if not temporary and out.ok:
        _geometry[path] = out
    return out

## Cached still of a built-in circuit rendered from the real race scene (tests/render_ui_v2_tracks.gd); null for player
## tracks and anything not rendered (the card then shows its compiled outline only).
static func track_preview(track_id: String) -> Texture2D:
    var path: String = "res://assets/ui/v2/tracks/%s.jpg" % track_id
    return load(path) as Texture2D if track_id != "" and ResourceLoader.exists(path) else null

static func track_kind(path: String) -> String:
    var g: Dictionary = track_geometry(path)
    if not bool(g.ok):
        return "TRACK"
    return "CIRCUIT" if bool(g.closed) else "OPEN ROUTE"

# ------------------------------------------------------------------ park

static func park_progress() -> Vector2i:
    var total: int = PARK_TUTORIAL.LESSONS.size()
    return Vector2i(mini(PARK_PROGRESS.completed().size(), total), total)
