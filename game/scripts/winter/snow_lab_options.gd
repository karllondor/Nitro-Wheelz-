extends RefCounted

static func depth_mm(weak_auto := false) -> int:
    return 95 if weak_auto else 120
