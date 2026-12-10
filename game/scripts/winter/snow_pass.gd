extends RefCounted
## One ordered contact stream drives the shared race, Park and layered-route fixture.
const Wheels = preload("snow_wheels.gd")
const FX = preload("winter_fx.gd")
const Drive = preload("surface_drive.gd")
const World = preload("winter_world.gd")
var wheels := Wheels.new()
var driver: Drive
var world: World
var effects: FX
var network: Node
var powder := 0.0

func _init(car: Node3D, track: Node3D, materials: World, model: Drive, fx: FX, net: Node = null) -> void:
    driver = model
    effects = fx
    world = materials
    network = net
    wheels.setup(car,track,world)

func place(pose: Transform3D, road: Dictionary) -> void:
    wheels.reset()
    wheels.step(driver,pose,0.0,0.0,0.0,0.0,false,false,road)
    driver.set_axle_contacts(wheels.front_contact,wheels.rear_contact)

func advance(pose: Transform3D, road: Dictionary, dt: float, gas: float, brake: float, hand: float,
        airborne: bool, cut: bool, seconds: float, recorder = null) -> void:
    var strokes := wheels.step(driver,pose,dt,gas,brake,hand,airborne,cut,road)
    var response := 1.0-exp(-18.0*dt)
    driver.set_axle_contacts(driver.front_contact.lerp(wheels.front_contact,response),
        driver.rear_contact.lerp(wheels.rear_contact,response))
    var slot := floori((seconds+0.000001)*FX.HZ)
    if not strokes.is_empty() or airborne or driver.speed_mps() < 0.1:
        powder = 0.0
    for stroke: Dictionary in strokes:
        var wheel: int = stroke.wheel
        var stamp: PackedInt32Array = stroke.stamp
        # Match disk and network precision at the live emitter too.
        var speed := roundf(float(stroke.speed)*100.0)*0.01
        if network != null:
            network.submit_snow(wheel,stamp,speed)
        else:
            var removed := roundf(clampf(world.snow_map.apply_stamp(stamp),0.0,1.0)*255.0)/255.0
            powder = maxf(powder,removed)
            effects.stamp_segment(slot,wheel,stamp,removed,speed)
            if recorder != null:
                recorder.record_snow(seconds,wheel,stamp,removed,speed)
    effects.powder_clock(seconds)
