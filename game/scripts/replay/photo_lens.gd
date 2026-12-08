extends RefCounted
## The focus plane follows the subject's camera-space Z, including after orbit/pan.
static func available() -> bool:
    return RenderingServer.get_current_rendering_method() in ["mobile", "forward_plus"] \
        and RenderingServer.get_rendering_device() != null

static func focus(camera: Camera3D, subject: Vector3) -> void:
    if not available():
        return
    var lens := camera.attributes as CameraAttributesPractical
    if lens == null:
        lens = CameraAttributesPractical.new()
        camera.attributes = lens
    var distance := maxf(camera.near, -camera.to_local(subject).z)
    lens.dof_blur_far_distance = distance + 2.5
    lens.dof_blur_far_transition = 5.0
    lens.dof_blur_far_enabled = true
    lens.dof_blur_amount = 0.16
