extends RefCounted
class_name NitroProFixtures
## NITRO PRO DRIVER LAB (#157): the owner-selected course matrix, resolved to real IDs.
## No track is invented or modified: Sweepers and Fuji Speedway Short are built-in circuits,
## the Park course is the QA70 Cargo Crossover V6 inside nitro_wheelz_park, and the Touge is a
## route produced by the PRODUCTION terrain-first generator (the same TT.generate_route the
## Track Builder's AUTO uses for a ROUTE on TOUGE MOUNTAIN, 12 m ROAD surface), pinned to the
## seeds of the repository's existing Touge open-route evidence (tests/capture_route_minimap.gd,
## owner issue #18: jp_touge terrain seed 7, route seed 7). The generated file is written only
## to the LAB profile; every trial records its SHA-256 (`track_sha256`), and the value the
## matrix was measured on is listed in docs/dev/pro_driver/COURSES.md.

const TT = preload("res://scripts/world/terrain/terrain_track.gd")
const CAT = preload("res://scripts/world/terrain/terrain_catalog.gd")
const FIELD = preload("res://scripts/world/terrain/terrain_field.gd")
const DIR := "user://nitro_pro_driver"
const TOUGE_TERRAIN_SEED := 7
const TOUGE_ROUTE_SEED := 7

const TRACKS := {
    "sweepers": {"label": "SWEEPERS", "path": "res://tracks/benchmark_sweepers.json", "id": "benchmark_sweepers"},
    "fuji": {"label": "FUJI SPEEDWAY SHORT", "path": "res://tracks/fuji_speedway_short.json", "id": "fuji_speedway_short"},
    "cargo": {"label": "DRIFT PARK · CARGO CROSSOVER V6", "path": "res://tracks/nitro_wheelz_park.json", "id": "nitro_wheelz_park"},
    "touge": {"label": "TOUGE · JP_TOUGE T7/R7 ROUTE", "path": "", "id": "route_7"},
}
const ORDER: Array[String] = ["sweepers", "fuji", "cargo", "touge"]

static func track_path(key: String) -> String:
    if key == "touge":
        return touge_path()
    return str((TRACKS.get(key, TRACKS.sweepers) as Dictionary).path)

static func touge_path() -> String:
    var path := DIR.path_join("touge_jp_touge_t%d_r%d.json" % [TOUGE_TERRAIN_SEED, TOUGE_ROUTE_SEED])
    if FileAccess.file_exists(path):
        return path
    DirAccess.make_dir_recursive_absolute(DIR)
    var desc: Dictionary = CAT.descriptor("jp_touge", TOUGE_TERRAIN_SEED)
    desc["road_style"] = "road"   # the builder's ROUTE topology defaults to the 12 m ROAD surface
    var field: NitroTerrainField = FIELD.new("jp_touge", TOUGE_TERRAIN_SEED)
    field.bake()
    var generated: Dictionary = TT.generate_route(TT.new_grid(), field, desc, TOUGE_ROUTE_SEED)
    if not bool(generated.get("ok", false)):
        push_error("Pro Driver: Touge route generation failed")
        return ""
    var data: Dictionary = generated["data"]   # stored exactly as the generator produced it
    var f := FileAccess.open(path, FileAccess.WRITE)
    if f == null:
        return ""
    f.store_string(JSON.stringify(data))
    f.close()
    return path
