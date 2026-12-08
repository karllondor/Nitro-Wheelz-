extends "res://scripts/ui/dev_quick_panel.gd"

func _audio() -> void:
    var host = audio
    var row := _row(body)
    _button(row,"ACOUSTIC",func(): host.set_comparison_mode(false); _page("AUDIO"))
    _button(row,"DYNAMICS",func(): host.set_comparison_mode(true); _page("AUDIO"))
    var next := _row(body)
    for id in [host.PEER,host.ID]:
        var button := _button(next,id,host.select.bind(id))
        button.disabled = id == host.PEER and not host.peer_factory.is_valid()
        _voices[id] = button
    super._audio()
    _voices["OPUS"].text = "OPUS 2.0"
    _voices["ASTRA"].text = "ASTRA 2.0"

func _refresh_audio() -> void:
    super._refresh_audio()
    if sheet != null and not _voices.is_empty():
        var host = audio
        status.text += " · DYNAMICS" if host.independent else " · ACOUSTIC"
