@abstract
extends RefCounted
## One block renderer per car. Gameplay supplies the control tick independently
## of the mixer clock. All implementations output stereo frames at 22050 Hz.
@abstract func apply_profile(engine: Dictionary) -> void
@abstract func set_state(speed_kmh: float, gas: float, slip: float, dt: float) -> void
@abstract func render(frames: int) -> PackedVector2Array
@abstract func impact(strength: float) -> void
@abstract func reset_state() -> void
