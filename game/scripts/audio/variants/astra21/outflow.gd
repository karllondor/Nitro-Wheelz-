extends "res://scripts/audio/variants/astra/astra_blowdown.gd"
## Carry the cylinder charge at ignition through to valve opening. Expansion
## duration varies with weak burn; a lightly filled cylinder vents less sharply.
var filling := 0.0
var port_bias_deg := 0.0
var _charges := PackedFloat32Array()

func schedule(ignition_cycle: float, bank: int, strength: float, deviation: float, rotary: bool) -> void:
    if _charges.is_empty():
        _charges.resize(QUEUE_MASK+1)
    _charges[_write] = filling
    var lag := port_bias_deg+clampf(-deviation,-0.3,0.9)*(3.0 if rotary else 6.0)
    super.schedule(ignition_cycle+lag/720.0,bank,strength,deviation,rotary)

func release(write_pos: int, age: float, shaft_rpm: float, idle: float, _at_load: float,
        energy: float, sample_rate: float, rotary: bool) -> void:
    var fill := clampf(_charges[_read],0.0,1.0)
    var residual := smoothstep(0.0,1.0,fill)
    super.release(write_pos,age,shaft_rpm,idle,residual,energy*lerpf(0.83,1.05,residual),sample_rate,rotary)
