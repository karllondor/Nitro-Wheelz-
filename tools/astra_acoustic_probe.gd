extends SceneTree
## Called by probe_astra_acoustics.py in a temporary, instrumented project.
## "ir" replaces the bank pressure at the header inlet. Other modes tap real signals.

func capture(voice: GDScript, engine: Dictionary, mode: String, rpm: int, load_value: float,
        bank: int, parity: int, reflections: bool, path: String) -> void:
    var synth = voice.new()
    synth.apply_profile(engine)
    synth.probe_mode = mode
    synth.probe_bank = bank
    synth.probe_at = 256 + parity
    synth.rpm = float(rpm)
    synth.target_rpm = float(rpm)
    synth.load = load_value
    synth.boost = 1.0 if rpm == 6000 else 0.0
    if not reflections:
        synth.header_reflect = 0.0
        synth.tail_reflect = 0.0
    var duration := 8192 if mode == "ir" else 44100
    var file := FileAccess.open(path, FileAccess.WRITE)
    for offset in range(0, duration, 256):
        var frames: PackedVector2Array = synth.render(mini(256, duration - offset))
        file.store_buffer(frames.to_byte_array())
    file.close()

func _initialize() -> void:
    var args := OS.get_cmdline_user_args()
    var voice := load("res://probe.gd") as GDScript
    for car in ["kitsune", "kaiju"]:
        var engine: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
                "res://cars/a86_" + car + ".json"))["engine"]
        for rpm_value in [int(engine["idle_rpm"]), 6000]:
            var rpm := int(rpm_value)
            var load_value := 1.0 if rpm == 6000 else 0.0
            var prefix := args[0].path_join("%s_%d_" % [car, rpm])
            for bank in [0, 1]:
                for parity in [0, 1]:
                    for reflections in [true, false]:
                        capture(voice, engine, "ir", rpm, load_value, bank, parity, reflections,
                                prefix + "ir_%d_%d_%d.f32" % [bank, parity, int(reflections)])
            capture(voice, engine, "shapers", rpm, load_value, 0, 0, true, prefix + "shapers.f32")
            capture(voice, engine, "inlets", rpm, load_value, 0, 0, true, prefix + "inlets.f32")
            if rpm == 6000:
                capture(voice, engine, "turbo", rpm, load_value, 0, 0, true, prefix + "turbo.f32")
    quit()
