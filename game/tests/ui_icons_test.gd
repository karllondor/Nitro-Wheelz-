extends SceneTree
## All approved/candidate SVGs must import as native vectors, stay visible at menu sizes and share the cache.
const ICONS = preload("res://scripts/ui/ui_icons.gd")
const STYLE = preload("res://scripts/ui/hud_style.gd")
## Icons the menus, pause menu, garage, desktop HUD buttons and chase line rely on.
const USED: Array[String] = ["back","play","restart","edit","chevron_right","chevron_down","star","camera","pause","forward","bolt","terminal"]
## Glyphs the old code drew as text; none of them exists in Exo 2 (checked below, so the test fails if a font update adds them).
const MISSING: Array[int] = [0x25C0,0x25B6,0x25B8,0x25BE,0x270E,0x21BB,0x2605]

func _initialize() -> void:
    call_deferred("_run")

func _fail(message: String) -> void:
    printerr("FAIL: ui icons: "+message)
    quit(1)

func _coverage(tex: Texture2D) -> float:
    var img: Image = tex.get_image()
    var lit: int = 0
    for y in range(img.get_height()):
        for x in range(img.get_width()):
            if img.get_pixel(x,y).a > 0.5:
                lit += 1
    return float(lit)/float(img.get_width()*img.get_height())

func _run() -> void:
    STYLE.ensure_settings()
    for code in MISSING:
        if STYLE.BOLD.has_char(code) or STYLE.SEMI.has_char(code):
            _fail("U+%04X is now in the Exo 2 fonts: re-check whether its icon is still needed" % code)
            return
    for icon in USED:
        if ICONS.svg(icon).is_empty():
            _fail("icon %s is not defined" % icon)
            return
        for px in [14.0,18.0,28.0]:
            for z in [1.0,1.5,2.0]:
                var tex: Texture2D = ICONS.texture(icon,px,z)
                if tex == null:
                    _fail("icon %s %.0f px x%.1f did not rasterise" % [icon,px,z])
                    return
                var side: int = clampi(roundi(px*z),8,512)
                if tex.get_width() != side or tex.get_height() != side:
                    _fail("icon %s is %dx%d, expected %dx%d real pixels" % [icon,tex.get_width(),tex.get_height(),side,side])
                    return
                var cov: float = _coverage(tex)
                # The supplied outline vectors use thinner strokes than the former generated set.
                if cov < 0.025 or cov > 0.80:
                    _fail("icon %s %.0f px x%.1f covers %.0f %% of its square (blank or solid)" % [icon,px,z,100.0*cov])
                    return
        if ICONS.texture(icon,18.0,1.0) != ICONS.texture(icon,18.0,1.0):
            _fail("icon %s is not cached" % icon)
            return
    if ICONS.names().size() != 93 or ICONS.canonical("star") == ICONS.canonical("star-filled"):
        _fail("expected 93 distinct SVG paths with separate star variants")
        return
    for name in ICONS.names():
        var source := ICONS.canonical(name)
        if source == null or source.get_source().is_empty():
            _fail("%s did not import as a native DPITexture" % name)
            return
        for side in [18,24,32,48]:
            var sample := ICONS.raster(name, side)
            if sample == null or sample.get_size() != Vector2.ONE * side or _coverage(sample) < 0.02 or _coverage(sample) > 0.80:
                _fail("%s is missing, blank, solid or incorrectly sized at %d px" % [name, side])
                return
    for alias in ICONS.ALIASES:
        if ICONS.texture(alias, 24.0) != ICONS.raster(ICONS.ALIASES[alias], 24.0):
            _fail("%s does not resolve to its canonical cached raster" % alias)
            return
    # colour: the SVG carries the requested colour (white icons are tinted by the button's icon colours)
    var gold: Texture2D = ICONS.texture("star",24.0,1.0,STYLE.GOLD)
    var img: Image = gold.get_image()
    var found: bool = false
    for y in range(img.get_height()):
        for x in range(img.get_width()):
            var c: Color = img.get_pixel(x,y)
            if c.a > 0.9 and absf(c.r-STYLE.GOLD.r) < 0.05 and absf(c.g-STYLE.GOLD.g) < 0.05:
                found = true
    if not found:
        _fail("a gold star icon has no gold pixels")
        return
    # Button helper: icon set, caption kept, no glyph in the caption
    var b := Button.new()
    b.text = "BACK"
    ICONS.apply(b,"back",18.0,1.5)
    if b.icon == null or b.text != "BACK" or b.icon.get_width() != 27:
        _fail("ICONS.apply did not put a 27 px (18 x 1.5) icon on the button")
        return
    b.free()
    if ICONS.texture("no_such_icon",18.0) != null or ICONS.svg("no_such_icon") != "":
        _fail("an unknown icon must return null, not a blank texture")
        return
    print("PASS: 93 SVGs import and render at 18/24/32/48 px; %d legacy vector keys x 3 sizes x 3 window scales rasterise to real shapes (2.5–80 %% coverage), are cached and tinted, ICONS.apply sets a crisp real-pixel icon; the replaced glyphs (U+25C0 U+25B6 U+25B8 U+25BE U+270E U+21BB U+2605) are confirmed missing from Exo 2" % USED.size())
    print("NOT RUN: a real Web export render of the icons")
    quit(0)
