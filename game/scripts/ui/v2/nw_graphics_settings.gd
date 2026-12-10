extends RefCounted
class_name NWGraphicsSettings
## SETTINGS > GRAPHICS (UI/UX 2.0): the EXISTING render choices, reorganised (sprint-01 settings spec). Same storage and
## values as DEVELOPER > RENDER QUALITY / SURFACE POLISH / TREE SUN SHADOWS (dev_settings "developer" keys in
## nitro_dev.cfg), applied by race_environment at the next race. The ten player options are the five render profiles
## (AUTO / LOW / MEDIUM / HIGH / ULTRA) and the five legacy profiles as alternatives of ONE setting; developer LAB trials
## stay on the DEVELOPER page. No invented resolution / VSync / TAA / bloom options.
const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const DEV = preload("res://scripts/dev_settings.gd")
const QUALITY = preload("res://scripts/lighting/render_quality.gd")

static func env():
    return load("res://scripts/lighting/race_environment.gd")

static func build(content: VBoxContainer, L: Dictionary, refresh: Callable) -> void:
    var e = env()
    var u: float = float(L.u)
    var sq: int = e.shadow_quality()
    var names: Array = e.SHADOW_QUALITY_NAMES
    var trial: bool = sq >= int(e.TRIAL_BASE)
    var profile_base: int = int(e.TRIAL_BASE) - 5
    content.add_child(UI.label("RENDER PROFILE","NWCaps"))
    content.add_child(_profiles(profile_base, names, sq, L, refresh))
    content.add_child(UI.label("AUTO picks HIGH on desktop, MEDIUM on Android / desktop browsers, LOW on phone browsers, and steps down on slow frames.", "NWSmall", true))
    if sq >= profile_base + QUALITY.Profile.HIGH and QUALITY.opaque_fallback_required(OS.get_name(),
            RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()):
        var msaa_mode := QUALITY.powervr_msaa_lab_mode() if not trial else QUALITY.PowerVRMsaaLab.PROTECTED
        match msaa_mode:
            QUALITY.PowerVRMsaaLab.PROTECTED:
                content.add_child(UI.label("Races use MEDIUM on this GPU. Your selected profile is saved.", "NWSmall", true))
            QUALITY.PowerVRMsaaLab.NATIVE:
                content.add_child(UI.label("LAB uses the selected profile and its MSAA.", "NWSmall", true))
            QUALITY.PowerVRMsaaLab.OFF:
                content.add_child(UI.label("LAB uses the selected profile with MSAA off.", "NWSmall", true))
    content.add_child(UI.label("LEGACY RENDER PROFILES  •  ALTERNATIVES OF THE SAME SETTING","NWCaps"))
    if L.mobile:
        var legacy := OptionButton.new()
        legacy.name = "Legacy render profiles"
        legacy.accessibility_name = "Legacy render profile"
        for idx in profile_base:
            legacy.add_item(str(names[idx]), idx)
        legacy.select(sq if sq >= 0 and sq < profile_base else -1)
        if legacy.selected == -1:
            legacy.text = "CHOOSE LEGACY PROFILE"
        legacy.custom_minimum_size.y = L.target
        legacy.get_popup().max_size.y = roundi(L.size.y * 0.45)
        legacy.item_selected.connect(func(idx: int):
            _save("shadow_quality", idx, refresh))
        content.add_child(legacy)
    else:
        content.add_child(_chips(range(0, profile_base), names, sq, L, refresh, "Legacy profile "))
    if trial:
        content.add_child(UI.label("%s stays active until you close the app or choose a regular profile. Relaunching restores AUTO." % str(names[sq]), "NWKicker", true))
    content.add_child(UI.rule(L))
    var polished: bool = e.surface_polish_enabled()
    content.add_child(_toggle("SURFACE POLISH", polished, func():
        _save("surface_polish", not polished, refresh), L, "Graphics surface polish"))
    var ts: bool = e.tree_shadows()
    content.add_child(_toggle("TREE SUN SHADOWS  •  DAY / DAWN / GOLDEN HOUR", ts, func():
        _save("tree_shadows", not ts, refresh), L, "Graphics tree shadows"))
    content.add_child(UI.label("Changes apply to the next race. Same switches as DEVELOPER; stored apart from your game settings.", "NWSmall", true))

static func _save(key: String, value: Variant, refresh: Callable) -> void:
    var err := DEV.set_value("developer", key, value)
    # Rebuild the controls from the actual values, including after a failed save.
    refresh.call("" if err == OK else "Graphics setting could not be saved (%s)." % error_string(err))

## Equal integer widths within one row. Refit captions only when the available width changes.
static func _profiles(first: int, names: Array, current: int, L: Dictionary, refresh: Callable) -> Control:
    var u: float = L.u
    var gap := maxi(2, roundi(6.0 * u))
    var row := UI.hbox(gap, "Render profiles")
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    for idx in range(first, first + 5):
        var b := UI.button(str(names[idx]), _save.bind("shadow_quality", idx, refresh), L, "", "", "Render profile " + str(names[idx]))
        UI.set_selected(b, idx == current, "NWSegment")
        b.clip_text = true
        row.add_child(b)
    var fit := func() -> void:
        var width := floorf((row.size.x - gap * 4.0) / 5.0)
        if width <= 0.0:
            return
        for child in row.get_children():
            var b := child as Button
            b.custom_minimum_size.x = width
            var margins := b.get_theme_stylebox("normal").get_minimum_size().x
            var font := b.get_theme_font("font")
            var pixels := roundi((20.0 if L.mobile else 16.0) * u)
            while pixels > 1 and font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > width - margins:
                pixels -= 1
            b.add_theme_font_size_override("font_size", pixels)
    row.resized.connect(fit)
    row.ready.connect(fit)
    return row

static func _chips(values: Array, names: Array, current: int, L: Dictionary, refresh: Callable, prefix: String) -> Control:
    var u: float = float(L.u)
    var grid := HFlowContainer.new()
    grid.add_theme_constant_override("h_separation", roundi(8.0 * u))
    grid.add_theme_constant_override("v_separation", roundi(8.0 * u))
    for v in values:
        var idx: int = int(v)
        var on: bool = idx == current
        var b: Button = UI.button(str(names[idx]), func():
            _save("shadow_quality", idx, refresh), L, "NWSelected" if on else "", "", prefix + str(names[idx]))
        b.custom_minimum_size.x = 110.0 * u
        b.clip_text = false
        grid.add_child(b)
    return grid

static func _toggle(title: String, on: bool, action: Callable, L: Dictionary, node_name: String) -> Control:
    var row := UI.hbox(12.0 * float(L.u), node_name)
    var l := UI.label(title, "NWBody", true)
    l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(l)
    var b: Button = UI.button("ON" if on else "OFF", action, L, "NWSelected" if on else "", "", node_name + " toggle")
    b.custom_minimum_size.x = 120.0 * float(L.u)
    row.add_child(b)
    return row
