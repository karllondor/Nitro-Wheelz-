@abstract
extends RefCounted
## One block renderer per car. Gameplay supplies the control tick independently
## of the mixer clock. All implementations output stereo frames at 22050 Hz.
@abstract func apply_profile(engine: Dictionary) -> void
@abstract func set_state(speed_kmh: float, gas: float, slip: float, dt: float) -> void
@abstract func render(frames: int) -> PackedVector2Array
@abstract func impact(strength: float) -> void
@abstract func reset_state() -> void

## SPATIAL AUDIO 3.0 stems. With stem_mode on, a renderer that supports_stems() also writes its layers into
## `stems` (frames * STEM_COUNT, interleaved in Stem order) from the same per-sample state: one synthesis, one
## combustion clock. The stereo LEGACY render is unchanged when stem_mode is off. stem_active has bit (1 << layer)
## set for each layer that carried signal in the last block (a silent layer can be pushed as a cached zero block).
enum Stem { ENGINE, EXHAUST, INTAKE, TYRES, COLLISION }
const STEM_COUNT := 5
const STEM_NAMES := ["ENGINE", "EXHAUST", "INTAKE / TURBO", "TYRES", "COLLISION"]
var stem_mode := false
var stems := PackedFloat32Array()
var stem_active := 0

## True when render() really separates its layers (see the support matrix in docs/dev/handoffs/issue-135-spatial-audio.md).
func supports_stems() -> bool:
    return false

## Silent stems for a block a renderer produced without running its loop (engine OFF).
func clear_stems(frames: int) -> void:
    stems = PackedFloat32Array()
    if stem_mode:
        stems.resize(frames*STEM_COUNT)
    stem_active = 0
