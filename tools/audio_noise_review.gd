extends SceneTree
## Invoked by audio_noise_review.py inside a temporary minimal project.
## Mirrors the original fixed-RPM review probe; not a game or approval gate.
const SR: int = 22050
const BLOCK: int = 512
const SECONDS: int = 6

func _initialize() -> void:
    call_deferred("_run")

func _render(source: GDScript, engine: Dictionary, at_rpm: float, at_load: float) -> PackedVector2Array:
    # Fresh instances retain each source's existing deterministic RNG seeds.
    # reset_state alone does not reseed every RNG, hence never reuse a synth.
    var synth = source.new()
    synth.apply_profile(engine)
    synth.reset_state()
    var pcm := PackedVector2Array()
    for block in range(int(ceil(float(SECONDS * SR) / BLOCK))):
        synth.set_state(0.0, at_load, 0.0, float(BLOCK) / SR)
        synth.rpm = at_rpm
        synth.target_rpm = at_rpm
        pcm.append_array(synth.render(BLOCK))
    return pcm

func _run() -> void:
    var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://review.json"))
    var records: Array = []
    for variant in ["before", "clean"]:
        var source: GDScript = load("res://" + variant + ".gd")
        if source == null or not source.can_instantiate():
            printerr("Unable to load synth: ", variant)
            quit(1)
            return
        for car in config.cars:
            var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://cars/" + car + ".json"))
            for spec in config.specs:
                var at_rpm: float = float(profile.engine.idle_rpm) if spec[1] == null else float(spec[1])
                var at_load: float = float(spec[2])
                var pcm: PackedVector2Array = _render(source, profile.engine, at_rpm, at_load)
                var bytes: PackedByteArray = pcm.to_byte_array()
                var filename: String = car + "_" + spec[0] + "_" + variant + ".f32"
                var file := FileAccess.open(str(config.out).path_join(filename), FileAccess.WRITE)
                if file == null:
                    printerr("Unable to write ", filename, ": ", FileAccess.get_open_error())
                    quit(1)
                    return
                file.store_buffer(bytes)
                file.close()
                var record: Dictionary = {"car": car, "spec": spec[0], "variant": variant,
                    "rpm": at_rpm, "load": at_load, "frames": pcm.size(), "file": filename,
                    "repeat_same_samples": null}
                if car == "a86_kaiju" and spec[0] == "idle":
                    record.repeat_same_samples = bytes == _render(source, profile.engine, at_rpm, at_load).to_byte_array()
                records.append(record)
                print("RENDER ", filename, " frames=", pcm.size(), " repeat=", record.repeat_same_samples)
    var report := FileAccess.open(str(config.out).path_join("renders.json"), FileAccess.WRITE)
    if report == null:
        printerr("Unable to write renders.json")
        quit(1)
        return
    report.store_string(JSON.stringify(records, "  ") + "\n")
    report.close()
    quit(0)
