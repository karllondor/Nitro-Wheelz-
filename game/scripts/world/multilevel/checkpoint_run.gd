extends RefCounted
const Route = preload("layered_route.gd")

var route: Route
var direction := 1
var last := {}
var checkpoint := {}
var lap := 1
var passed := 0
var _gates: Array[Dictionary] = []
var _next := 0
var _travel := 0.0
var _banked_travel := 0.0

## Gates are authored in forward order. The first one is start/finish.
func start(course: Route, gates: Array, reverse: bool) -> void:
    route = course
    direction = -1 if reverse else 1
    last = route.frame(gates[0][0], gates[0][1])
    checkpoint = last
    _gates.clear()
    for i in range(1, gates.size()):
        var gate: Array = gates[gates.size() - i if reverse else i]
        _gates.append(route.frame(gate[0], gate[1]))
    _gates.append(last)
    _next = 0
    lap = 1
    passed = 0
    _travel = 0
    _banked_travel = 0

## Only feed continuous, on-road physics samples. Gate credit additionally
## requires crossing the gate plane on this traversal. Respawn rewinds distance.
func advance(contact: Dictionary) -> void:
    if contact.is_empty() or not contact.on_road:
        return
    var before := _travel
    _travel += direction * route.arc_delta(last.arc_m, contact.arc_m)
    last = contact
    var gate := _gates[_next]
    var start_arc: float = _gates.back().arc_m
    var offset := fposmod(direction * (gate.arc_m - start_arc), route.length_m)
    if _next == _gates.size() - 1:
        offset = route.length_m
    var target := (lap - 1) * route.length_m + offset
    if before < target and _travel >= target:
        checkpoint = gate
        _banked_travel = target
        passed += 1
        _next += 1
        if _next == _gates.size():
            _next = 0
            lap += 1

func on_current_lap() -> bool:
    return _travel >= (lap - 1) * route.length_m - 0.00001

func respawn() -> Dictionary:
    last = checkpoint
    _travel = _banked_travel
    return checkpoint
