extends Node
## REF LAB 1.7 (#161 Phase D, owner: "Prepare a selectable AI DRIVER mode so I can watch the trained driver in
## the LAB"). Added to the reference race by nti_ref_session.gd when the hub started an AI DRIVER run.
##   * the trained θ of the chosen car + profile (bundled checkpoint, res://scripts/track_intel/driver/checkpoints/), or the
##     profile's untrained starting values when there is none (said on screen);
##   * the plan is built HERE, from this track's geometry and briefing + θ (no replay, any non-holdout track);
##   * the #157 Pro Driver session drives through the InputMap actions only (nti_ref_pro_session.gd), seed 1;
##   * isolation: recorder off (hub), the race's result screen is not used (#157 results_open), the result panel
##     is labelled AI DRIVER and appears at the finish only (nti_ref_session.gd);
##   * a keyboard / gamepad input, or TAKE OVER, hands the car back to the player.
## Mondello (REF-04) and Warsaw (REF-05) are held-out tests: the AI DRIVER does not run there.

const THETA = preload("res://scripts/track_intel/driver/nti_driver_theta.gd")
const REF_SESSION = preload("res://scripts/track_intel/driver/nti_ref_pro_session.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const SETTING := "nitro/ref_lab/ai_driver"
const SETTING_PROFILE := "nitro/ref_lab/ai_profile"
const SETTING_TELEMETRY := "nitro/ref_lab/ai_telemetry"
const CKPT_DIR := "res://scripts/track_intel/driver/checkpoints"
const HOLDOUT := ["REF-04", "REF-05"]
const TRAINED_ON := "REF-01"

var race: Node
var session: Node                 # nti_ref_session.gd
var drv = null                    # nti_ref_pro_session.gd while driving
var profile := "PRO"
var car := ""
var ckpt := {}
var status := "waiting"
var label_text := ""
var _tele: Label
var _layer: CanvasLayer
var _box: VBoxContainer
var _takeover: Button

static func requested() -> bool:
	return bool(ProjectSettings.get_setting(SETTING, false))

static func checkpoint_path(car_variant: String, prof: String) -> String:
	return CKPT_DIR.path_join("theta_%s_%s_%s.json" % [TRAINED_ON, car_variant, prof])

## Verdict of a bundled checkpoint ("" = none), for the hub.
static func checkpoint_verdict(car_variant: String, prof: String) -> String:
	var d: Dictionary = THETA.load_checkpoint(checkpoint_path(car_variant, prof))
	return str(d.get("verdict", "")) if not d.is_empty() else ""

func setup(race_node: Node, session_node: Node) -> void:
	race = race_node
	session = session_node
	name = "NTI AI driver"
	profile = str(ProjectSettings.get_setting(SETTING_PROFILE, "PRO"))
	if not THETA.GATES.has(profile):
		profile = "PRO"
	car = CARS.selected()
	ckpt = THETA.load_checkpoint(checkpoint_path(car, profile))

func _ready() -> void:
	var ref_id: String = str(session.layout.ref_id)
	if ref_id in HOLDOUT:
		status = "locked"
		label_text = "AI DRIVER LOCKED · %s is a held-out test track (validation stage only)" % ref_id
		_build_ui()
		return
	var theta: Dictionary = ckpt.get("theta", THETA.defaults(profile))
	var plan: Dictionary = THETA.plan_with_skill(theta, ckpt.get("skill", {}), session.layout, session.track, car, profile,
		session.recorder.judge.car_dims)
	drv = REF_SESSION.new()
	drv.touch_takeover = false
	drv.attach_reference(race, "PRO", 1, "mpc", session.layout, plan, THETA.overrides(theta))
	drv.disengaged.connect(_on_disengaged)
	race.set_meta("nti_ai_driver", {"profile": profile, "car": car, "verdict": str(ckpt.get("verdict", "UNTRAINED DEFAULTS")),
		"trained_on": str(ckpt.get("trained_on", "-"))})
	if race.touch != null:
		race.touch.visible = false
		race.touch.set_process_input(false)
	status = "driving"
	var where: String = "trained here" if ref_id == TRAINED_ON else "not trained here: generalisation test"
	label_text = "AI DRIVER · %s · %s · %s · %s" % [THETA.LABELS[profile], CARS.info(car).get("name", car),
		str(ckpt.get("verdict", "UNTRAINED DEFAULTS")), where]
	_build_ui()

func _on_disengaged(reason: String) -> void:
	status = "handed back (%s)" % reason
	if race != null and race.touch != null:
		race.touch.visible = true
		race.touch.set_process_input(true)
	if _takeover != null:
		_takeover.visible = false

func take_over() -> void:
	if drv != null and is_instance_valid(drv):
		drv.stop("manual_takeover")

func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 24
	_layer.name = "AI driver"
	add_child(_layer)
	var vp := get_viewport().get_visible_rect().size
	var fpx := clampi(int(minf(vp.x, vp.y) / 40.0), 11, 26)
	var box := VBoxContainer.new()
	box.offset_left = 8.0              # UI placement (left edge, under the LAB zone card: _place_box)
	box.offset_top = vp.y * 0.30
	box.custom_minimum_size = Vector2(minf(vp.x * 0.62, fpx * 30.0), 0)
	_layer.add_child(box)
	_box = box
	var bg := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.08, 0.72)
	sb.set_content_margin_all(8)
	bg.add_theme_stylebox_override("panel", sb)
	box.add_child(bg)
	_tele = Label.new()
	_tele.name = "AI telemetry"
	_tele.add_theme_font_size_override("font_size", fpx)
	_tele.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bg.add_child(_tele)
	if status == "driving":
		_takeover = Button.new()
		_takeover.name = "TakeOver"
		_takeover.text = "TAKE OVER"
		_takeover.add_theme_font_size_override("font_size", fpx)
		_takeover.custom_minimum_size = Vector2(0, fpx * 2.2)
		_takeover.pressed.connect(take_over)
		box.add_child(_takeover)
	_update_text()

func _process(_dt: float) -> void:
	if _tele != null:
		_update_text()
	_place_box()

## 1.7: the AI panel sits under the LAB's NEXT-zone card (its height depends on the HUD scale and the zone text),
## never over it; at least 30 % down the screen.
func _place_box() -> void:
	if _box == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var top := vp.y * 0.30
	var n = session.get("next_label") if session != null else null
	if n != null and is_instance_valid(n):
		var c: Node = n
		while c != null and c is Control:
			if c is PanelContainer or c is Panel:
				top = maxf(top, (c as Control).get_global_rect().end.y + 10.0)
			c = c.get_parent()
	_box.offset_top = minf(top, vp.y * 0.55)

## Body clearance of the rear corners and the rear bumper centre to the real wall (amendment 1, option B).
func rear_clearance() -> float:
	var track = session.track
	var m = race.model
	var fwd := Vector2(sin(m.heading), -cos(m.heading))
	var rgt := Vector2(cos(m.heading), sin(m.heading))
	var pts := PackedVector2Array()
	for o in track.BODY_PROBES:
		if o.x < -0.99:
			pts.append(m.position + fwd * (o.x * track.body_half_length) + rgt * (o.y * track.body_half_width))
	return track.wall_clearance_min(pts, int(track.sample_info(m.position)["index"]))

func _update_text() -> void:
	var t := [label_text]
	if status != "locked" and bool(ProjectSettings.get_setting(SETTING_TELEMETRY, true)):
		var m = race.model
		var th: Dictionary = ckpt.get("theta", THETA.defaults(profile))
		t.append("angle %3.0f° (target %.0f°) · %3.0f km/h · rear to wall %.2f m" % [absf(m.drift_angle), float(th["beta_deg"]),
			m.speed_mps() * 3.6, rear_clearance()])
		t.append("gap aim %.2f m · state %s" % [float(th["rear_gap_m"]), status if drv == null or not is_instance_valid(drv) else str(drv.ctrl.state) if drv.ctrl != null else status])
	elif status != "driving":
		t.append(status)
	_tele.text = "\n".join(t)
