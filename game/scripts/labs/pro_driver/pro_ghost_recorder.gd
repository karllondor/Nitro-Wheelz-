extends "res://scripts/replay/replay_recorder.gd"
## NITRO PRO DRIVER LAB (#157): the production replay recorder, unchanged in what it samples,
## with ONE difference: completing a take does not write the player's last.nwr or auto-save to
## the player's library. The LAB session saves driver takes explicitly, tagged as autonomous
## demonstration data, with the production ReplayStore writer (same NWRP format).

func _complete() -> void:
    completed = true
