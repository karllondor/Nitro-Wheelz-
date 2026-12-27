extends RefCounted
## Practical keeps Photo Pro's existing framing properties under Camera3D control.
## Physical on Camera3D would also own FOV, near/far and keep_aspect.
const TimeOfDay = preload("res://scripts/lighting/time_of_day.gd")
var exposure_ev := 0.0
var depth := 0.0
var focus_m := 10.0
var time_override := -1
var attributes := CameraAttributesPractical.new()
var _source_env: Environment
var _grade := -2
var _local_env: Environment
var _applied_focus := -1.0
var _applied_depth := -1.0

static func native_depth() -> bool:
    return RenderingServer.get_current_rendering_method() in ["mobile","forward_plus"]

func snapshot() -> Dictionary:
    return {"exposure":exposure_ev,"depth":depth,"focus":focus_m,"time":time_override}

func restore(settings: Dictionary) -> void:
    exposure_ev = _number(settings.get("exposure",0.0),0.0,-2.0,2.0)
    depth = _number(settings.get("depth",0.0),0.0,0.0,0.35)
    focus_m = _number(settings.get("focus",10.0),10.0,0.5,60.0)
    var time: Variant = settings.get("time",-1)
    time_override = time if TimeOfDay.valid(time) else -1

static func _number(value: Variant, fallback: float, low: float, high: float) -> float:
    if (value is int or value is float) and is_finite(float(value)):
        return clampf(float(value),low,high)
    return fallback

func apply(camera: Camera3D, grade: int) -> void:
    var enabled := native_depth() and depth > 0.0 and not camera.get_viewport().transparent_bg
    if enabled and (_applied_focus != focus_m or _applied_depth != depth):
        _applied_focus = focus_m
        _applied_depth = depth
        attributes.dof_blur_near_enabled = true
        attributes.dof_blur_far_enabled = true
        attributes.dof_blur_amount = depth
        attributes.dof_blur_near_distance = maxf(0.12, focus_m - 1.8)
        attributes.dof_blur_far_distance = focus_m + 2.5
        attributes.dof_blur_near_transition = 1.5
        attributes.dof_blur_far_transition = 6.0
    var selected := attributes if enabled else null
    if camera.attributes != selected:
        camera.attributes = selected

    # A camera-local copy applies exposure before tonemapping, including on
    # Compatibility, without modifying the borrowed race's Environment.
    var source := camera.get_world_3d().environment
    if is_zero_approx(exposure_ev) or source == null:
        camera.environment = null
        return
    if source != _source_env or grade != _grade:
        _source_env = source
        _grade = grade
        _local_env = source.duplicate()
    var amount := source.tonemap_exposure * pow(2.0, exposure_ev)
    if not is_equal_approx(_local_env.tonemap_exposure,amount):
        _local_env.tonemap_exposure = amount
    if camera.environment != _local_env:
        camera.environment = _local_env
