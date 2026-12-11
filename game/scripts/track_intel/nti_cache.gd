extends RefCounted
class_name NitroTrackGeometryCache
## NITRO TRACK INTELLIGENCE 1.0 · Phase A (#158): derived, NON-AUTHORITATIVE in-memory cache of
## NitroTrackGeometry views. Keyed by (source key, direction, contract version): editing the track
## geometry, reversing it or bumping the contract version always produces a different key, so a
## stale view is never returned. Nothing is written to a track file or the save profile; the
## track JSON stays the only authority and the cache can be dropped at any time.

const GEOM = preload("res://scripts/track_intel/nti_geometry.gd")
const ADAPTERS = preload("res://scripts/track_intel/nti_adapters.gd")
const CAPACITY := 12

static var _entries := {}
static var _order: Array[String] = []
static var hits := 0
static var misses := 0

static func key_for(data: Dictionary, direction := 1) -> String:
    return ADAPTERS.source_key(data, direction)

## Geometry of a saved track in the requested direction (+1 authored, -1 reversed).
static func for_data(data: Dictionary, direction := 1):
    var key := key_for(data, direction)
    if _entries.has(key):
        hits += 1
        _order.erase(key)
        _order.append(key)
        return _entries[key]
    misses += 1
    var g = ADAPTERS.from_data(data)
    if g != null and direction < 0:
        g = g.reversed()
        g.source_key = key
    if g == null:
        return null
    _entries[key] = g
    _order.append(key)
    while _order.size() > CAPACITY:
        _entries.erase(_order.pop_front())
    return g

static func clear() -> void:
    _entries.clear()
    _order.clear()
    hits = 0
    misses = 0

static func size() -> int:
    return _entries.size()
