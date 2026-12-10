extends RefCounted
class_name NitroDevSettings
## Developer / test settings (v0.1.32), kept apart from the player's
## settings: user://nitro_dev.cfg. The player's file (nitro_settings.cfg:
## volumes, accent, sound) is never touched by DEVELOPER switches, and
## RESET DEFAULTS here never resets the player's choices.
##
## Older builds kept these in nitro_settings.cfg [developer] / [physics_dev];
## they are moved here once (first read) and removed from the player file.
## Every option, its range, default and effect: docs/DEVELOPER_MODE.md.
const PATH: String = "user://nitro_dev.cfg"
const PLAYER_PATH: String = "user://nitro_settings.cfg"
const LEGACY_SECTIONS: Array[String] = ["developer","physics_dev"]
const RENDER_QUALITY_NAMES := ["STANDARD", "SOFT", "SOFT + 4096", "SOFT + 4096 HIGH PRECISION", "HARD + 4096",
    "AUTO", "LOW", "MEDIUM", "HIGH", "ULTRA",
    "LAB 4096", "LAB 8192", "LAB 16384", "LAB SS 150%", "LAB SS 200%"]
const RENDER_PROFILE_BASE := 5
const RENDER_LAB_BASE := 10
const RENDER_SAVE_STAGE := PATH + ".render.tmp"

static var _migrated: bool = false
## Transient diagnostic override. The requested quality remains intact on disk.
static var recovery_low := false
static var _render_lab := -1

static func _cfg() -> ConfigFile:
    _migrate()
    var cfg := ConfigFile.new()
    cfg.load(PATH)
    return cfg

static func get_value(section: String, key: String, default: Variant) -> Variant:
    return _cfg().get_value(section,key,default)

static func set_value(section: String, key: String, value: Variant) -> Error:
    if section == "developer" and key == "shadow_quality":
        return set_render_quality(int(value))
    var cfg: ConfigFile = _cfg()
    cfg.set_value(section,key,value)
    return cfg.save(PATH)

## Read without migrating or writing preferences during recorder startup.
static func black_box_requested() -> bool:
    var cfg := ConfigFile.new()
    return cfg.load(PATH) == OK and cfg.get_value("developer", "black_box_recording", false) == true

static func render_quality() -> int:
    if recovery_low:
        return RENDER_PROFILE_BASE + 1
    if _render_lab >= RENDER_LAB_BASE:
        return _render_lab
    var stored := int(get_value("developer", "shadow_quality", RENDER_PROFILE_BASE))
    # Older builds persisted pending LAB choices. A cold process never arms
    # an experiment from disk, including after an upgrade from those builds.
    return stored if stored >= 0 and stored < RENDER_LAB_BASE else RENDER_PROFILE_BASE

static func set_render_quality(option: int) -> Error:
    if option < 0 or option >= RENDER_QUALITY_NAMES.size():
        return ERR_INVALID_PARAMETER
    var lab := option >= RENDER_LAB_BASE
    if not lab:
        _render_lab = -1
    var err := _save_render_quality(RENDER_PROFILE_BASE if lab else option)
    if err == OK and lab:
        _render_lab = option
    elif err != OK and lab:
        print("NITRO_RENDER trial denied: cannot persist and verify AUTO recovery (%s)" % error_string(err))
    return err

static func _save_render_quality(option: int) -> Error:
    _migrate()
    var cfg := ConfigFile.new()
    var err := cfg.load(PATH)
    if err != OK and err != ERR_FILE_NOT_FOUND:
        return err
    cfg.set_value("developer", "shadow_quality", option)
    # Replace the file atomically after checking the staged write. A process
    # kill during the write must not truncate unrelated developer preferences.
    err = cfg.save(RENDER_SAVE_STAGE)
    if err != OK:
        return err
    if _render_quality_saved(RENDER_SAVE_STAGE, option):
        err = DirAccess.rename_absolute(RENDER_SAVE_STAGE, PATH)
        if err == OK and _render_quality_saved(PATH, option):
            return OK
    DirAccess.remove_absolute(RENDER_SAVE_STAGE)
    return ERR_FILE_CANT_WRITE if err == OK else err

static func _render_quality_saved(path: String, option: int) -> bool:
    var saved := ConfigFile.new()
    return saved.load(path) == OK and saved.get_value("developer", "shadow_quality", -1) == option

static func set_section(section: String, values: Dictionary) -> void:
    var cfg: ConfigFile = _cfg()
    for k in values.keys():
        cfg.set_value(section,k,values[k])
    cfg.save(PATH)

## DEVELOPER > RESET DEFAULTS: every developer / test option back to its
## default (the file is removed); the player's settings stay.
static func reset_defaults() -> void:
    _render_lab = -1
    _migrate()
    if FileAccess.file_exists(PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))

## Text of the current developer settings (preset export / bug reports).
static func as_text() -> String:
    var cfg: ConfigFile = _cfg()
    var lines: PackedStringArray = ["; Nitro Wheelz developer preset %s" % str(ProjectSettings.get_setting("application/config/version",""))]
    for section in cfg.get_sections():
        lines.append("[%s]" % section)
        for key in cfg.get_section_keys(section):
            lines.append("%s=%s" % [key,var_to_str(cfg.get_value(section,key))])
    if cfg.get_sections().is_empty():
        lines.append("; all defaults")
    return "\n".join(lines)

## DEVELOPER > EXPORT PRESET: writes user://nitro_dev_preset_<time>.cfg and
## copies the same text to the clipboard (paste it into a bug report).
static func export_preset() -> String:
    var stamp: String = Time.get_datetime_string_from_system(false,true).replace(":","").replace("-","").replace(" ","_")
    var path: String = "user://nitro_dev_preset_%s.cfg" % stamp
    var text: String = as_text()
    var f := FileAccess.open(path,FileAccess.WRITE)
    if f != null:
        f.store_string(text+"\n")
        f.close()
    if DisplayServer.get_name() != "headless":
        DisplayServer.clipboard_set(text)
    return path

static func _migrate() -> void:
    if _migrated:
        return
    _migrated = true
    var player := ConfigFile.new()
    if player.load(PLAYER_PATH) != OK:
        return
    var moved: bool = false
    var dev := ConfigFile.new()
    dev.load(PATH)
    for section in LEGACY_SECTIONS:
        if not player.has_section(section):
            continue
        for key in player.get_section_keys(section):
            if not dev.has_section_key(section,key):
                dev.set_value(section,key,player.get_value(section,key))
        player.erase_section(section)
        moved = true
    if moved:
        dev.save(PATH)
        player.save(PLAYER_PATH)
