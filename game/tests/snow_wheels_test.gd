extends SceneTree
const Wheels = preload("res://scripts/winter/snow_wheels.gd")
const Drive = preload("res://scripts/winter/surface_drive.gd")
const Catalog = preload("res://scripts/vehicles/car_catalog.gd")
const Lada = preload("res://scripts/vehicles/lada_lowpoly.gd")
const Coupe = preload("res://scripts/vehicles/coupe_lowpoly.gd")
const ParkSite = preload("res://scripts/park/park_site.gd")
const FRESH := Vector4(0,0,1,0)
const ICE := Vector4(0,0,0,1)
const DRY := Vector4(1,0,0,0)
var failures := 0

class AxleMap:
    func sample(p: Vector3) -> Vector4:
        return Vector4(0,0,0,1) if p.z >= 0 else Vector4(0,0,1,0)

class TestWorld:
    var snow_map := AxleMap.new()
    var roof := false
    func exposure(p: Vector2, _y: float) -> float:
        return float(p.x < 0) if roof else 1.0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, label: String) -> void:
    if not ok:
        push_error(label)
        failures += 1

func run() -> void:
    var road := Node3D.new()
    root.add_child(road)
    var world := TestWorld.new()
    var up := {"normal":Vector3.UP}
    var flat := Transform3D.IDENTITY
    var wheels := Wheels.new()
    var unit := Drive.new()
    var models: Array[Node3D] = []
    for key in Catalog.CARS:
        models.append(Catalog.make(key))
    models.append(Lada.new())
    models.append(Coupe.new())
    var fitments := {}
    var measured_kaiju := false
    for car in models:
        car.scale = Vector3.ONE * 1.15
        root.add_child(car)
        wheels.setup(car, road, world)
        check(wheels.hubs.size() == 4 and wheels.hubs[0].z < wheels.hubs[2].z and wheels.hubs[0].x < wheels.hubs[1].x, "actual front/side assignment")
        for i in 4:
            check(wheels.half_widths[i] > 0.09 and wheels.half_widths[i] < 0.23 and wheels.radii[i] > 0.29 and wheels.radii[i] < 0.47, "unscaled or invalid tyre size")
        fitments[str(wheels.radii[0]) + "/" + str(wheels.half_widths[2])] = true
        if car is NitroGlbCar and car.variant == "a86_kaiju":
            measured_kaiju = true
            check(wheels.radii[2] > wheels.radii[0], "factory stagger preserved")
        car.free()
    check(measured_kaiju,"missing staggered Kaiju geometry")
    check(fitments.size() >= 5, "model-specific tyre dimensions")
    var lada := Lada.new()
    root.add_child(lada)
    wheels.setup(lada, road, world)
    wheels.step(unit, flat, 0, 0, 0, 0, false, false, up)
    check(wheels.front_contact == FRESH and wheels.rear_contact == ICE, "axle sampling")
    unit.set_axle_contacts(FRESH, ICE)
    var dry := Drive.new()
    dry.set_contact(DRY)
    check(is_equal_approx(unit.front_grip, dry.front_grip*0.65) and is_equal_approx(unit.rear_grip, dry.rear_grip*0.33), "front/rear RWD calibration")
    check(is_equal_approx(unit.drive_accel, dry.drive_accel*0.41) and is_equal_approx(unit.brake_accel,dry.brake_accel*(0.62*0.49+0.38*0.30)), "rear drive, two-axle braking")
    var empty := wheels.step(unit,flat,0.05,0,0,0,false,false,up)
    check(empty.is_empty(), "idle cannot deform snow")
    unit.velocity = Vector2(4.5,-21)
    unit.wheel_spin = 0.65
    flat.origin = Vector3(0.225,0,-1.05)
    var first := wheels.step(unit,flat,0.05,1,0,0,false,false,up)
    check(first.size() == 4,"four grounded wheel contacts")
    if first.size() == 4:
        var stamp: PackedInt32Array = first[2].stamp
        check(stamp[6] == roundi(wheels.half_widths[2]*1000) and stamp[7] == roundi(wheels.radii[2]*1000), "correct rolling dimensions")
        check(stamp[10] > first[0].stamp[10] and abs(stamp[9]) > 5 and stamp[8] > 0, "drift, spin and tyre pressure")
        flat.origin += Vector3(.225,0,-1.05)
        var next := wheels.step(unit,flat,0.05,0,1,0,false,false,up)
        for i in next.size():
            check(first[i].stamp.slice(3,6) == next[i].stamp.slice(0,3), "continuous path at speed")
    flat.origin.y = 5.0
    check(wheels.step(unit,flat,0.1,1,0,0,true,false,up).is_empty(), "airborne retains no wheel imprint")
    flat.origin.z -= 16
    flat.origin.y = 0
    check(wheels.step(unit,flat,0.05,1,0,0,false,false,up).is_empty(), "new anchor on landing")
    flat.origin.x = -98
    check(wheels.step(unit,flat,0.05,1,0,0,false,false,up).is_empty(), "teleport cannot cut a lane")
    world.roof = true
    unit.velocity = Vector2(20,0)
    unit.wheel_spin = 0
    flat.origin = Vector3(-4,0,4)
    wheels.step(unit,flat,0,0,0,0,false,true,up)
    var accepted := 0
    for i in 24:
        flat.origin.x += 0.4
        for stroke in wheels.step(unit,flat,0.02,0,0,0,false,false,up):
            accepted += 1
            check(stroke.stamp[0] <= 0 and stroke.stamp[3] <= 0, "roof boundary clipped")
    check(accepted > 4 and wheels.front_contact == DRY and wheels.rear_contact == DRY,"all four tyres in shelter return dry")
    var slope := {"normal":Vector3(0,1,0.3).normalized()}
    world.roof = false
    flat.origin = Vector3(0,8,0)
    wheels.step(unit,flat,0,0,0,0,false,true,slope)
    check(wheels.points[0].y > 8.2 and wheels.points[2].y < 7.9, "upper deck with sloped contact plane")
    _cargo_decks(wheels,lada,unit,world)
    lada.free()
    road.free()
    if failures == 0:
        print("PASS: four live tire contacts, ",fitments.size()," fitments, both axles, crossings, air and roof")
    quit(1 if failures else 0)

func _cargo_decks(wheels, car: Node3D, unit, world) -> void:
    var park := NitroParkTrack.new()
    wheels.setup(car,park,world)
    for index in [ParkSite.CARGO_APPROACH,ParkSite.CARGO_LANDING]:
        park.stunt_deck = ParkSite.RAMPS.size() + index
        var ramp: Dictionary = ParkSite.ramp(park.stunt_deck)
        var start: Vector2 = ramp.start
        var direction: Vector2 = ramp.dir
        var run := float(ramp.run)
        var roof_length := float(ramp.get("flat",0.0))
        var rise := float(ramp.rise)
        var positions := [run * 0.5] if index == ParkSite.CARGO_APPROACH else [roof_length * 0.5,(roof_length + run) * 0.5]
        for progress: float in positions:
            var position := start + direction * progress
            var pose := Transform3D(Basis.IDENTITY,Vector3(position.x,0.0,position.y))
            wheels.step(unit,pose,0,0,0,0,false,true)
            for point: Vector3 in wheels.points:
                var along := (Vector2(point.x,point.z) - start).dot(direction)
                var expected := rise * along / run if index == ParkSite.CARGO_APPROACH else rise
                if index == ParkSite.CARGO_LANDING and progress > roof_length:
                    expected = rise * (run - along) / (run - roof_length)
                check(absf(point.y - expected - Wheels.ROAD_SKIN) < 0.001,
                    "Cargo deck %d at %.2f m must use its own floor profile" % [index,progress])
    park.free()
