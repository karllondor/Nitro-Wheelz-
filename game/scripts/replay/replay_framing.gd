extends RefCounted
## Shift the gaze so the subject sits at the authored screen position.
## Coordinates are fractions of the frame, with right and down positive.
static func aim(eye: Vector3, subject: Vector3, fov: float, aspect: float, offset: Vector2) -> Vector3:
    var ray := subject-eye
    var right := ray.cross(Vector3.UP).normalized()
    var up := right.cross(ray.normalized())
    var half_height := ray.length()*tan(deg_to_rad(fov)*0.5)
    return subject - right*(2.0*half_height*aspect*offset.x) + up*(2.0*half_height*offset.y)
