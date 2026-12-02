extends RefCounted
## A single still of each customised Garage car, reused across scene changes and launches.
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const LOOK = preload("res://scripts/vehicles/car_cosmetics.gd")

static func factory_plate(car: String) -> String:
    var profile := CARS.cosmetic_profile(car)
    if CARS.factory_test_models() and LOOK.is_signature(LOOK.current(car, profile), profile):
        return "res://assets/ui/v2/loading/%s.webp" % car
    return ""

static func identity(car: String) -> String:
    var profile := CARS.cosmetic_profile(car)
    var choice := LOOK.current(car, profile)
    # Including the version invalidates older crops containing only the body.
    return "floor-v2/%s/%s" % [CARS.uses_factory_test_model(car), JSON.stringify(choice).sha256_text()]

static func path(car: String) -> String:
    return "user://loading_%s.png" % car

static func matches(car: String, key: String) -> bool:
    return not key.is_empty() and FileAccess.file_exists(path(car)) and FileAccess.file_exists(path(car)+".key") and FileAccess.get_file_as_string(path(car)+".key") == key

static func store(car: String, key: String, image: Image) -> Image:
    var crop := image.get_used_rect()
    if not crop.has_area():
        return null
    var still := image.get_region(crop)
    var scale := minf(1.0, 720.0 / maxf(still.get_width(), still.get_height()))
    if scale < 1.0:
        still.resize(maxi(1,roundi(still.get_width()*scale)), maxi(1,roundi(still.get_height()*scale)), Image.INTERPOLATE_BILINEAR)
    var file := path(car)
    if still.save_png(file+".tmp") == OK and DirAccess.rename_absolute(file+".tmp", file) == OK:
        var stamp := FileAccess.open(file+".key", FileAccess.WRITE)
        if stamp:
            stamp.store_string(key)
    return still
