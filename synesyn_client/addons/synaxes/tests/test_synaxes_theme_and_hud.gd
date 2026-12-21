extends SceneTree
## Nordic theme palette + HUD / projection depth invariants (Pillars 01–04).

const SynAxesThemeScript = preload("res://scripts/synaxes_theme.gd")
const AxisProjectionScript = preload(
	"res://addons/synaxes/scripts/pattern_space/axis_projection.gd"
)
const SandboxHudControllerScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_hud_controller.gd"
)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: int = 0
	failures += _expect(_test_palette_hex_values(), "Nordic mineral palette hex")
	failures += _expect(_test_theme_build(), "programmatic Theme build")
	failures += _expect(_test_hud_controller_state(), "HUD drawer / lens state")
	failures += _expect(_test_hud_layout_offsets(), "HUD layout offsets vs drawer")
	failures += _expect(_test_projection_depth_bounds(), "all 6 pairs depth frustum bounds")
	if failures == 0:
		print("PASS: test_synaxes_theme_and_hud (%d checks)" % 5)
		quit(0)
	else:
		printerr("FAIL: test_synaxes_theme_and_hud (%d failures)" % failures)
		quit(1)


func _expect(ok: bool, label: String) -> int:
	if ok:
		print("  ok — ", label)
		return 0
	printerr("  FAIL — ", label)
	return 1


func _test_palette_hex_values() -> bool:
	var palette: Dictionary = SynAxesThemeScript.palette_hex_map()
	var expected := {
		"provenance": "#46619C",
		"admissibility": "#2E7D78",
		"relational": "#6E5D9B",
		"override": "#C77734",
		"quarantine": "#B34B45",
		"graphite": "#353B47",
		"canvas_zenith": "#EEF2F7",
		"canvas_horizon": "#E7ECF3",
		"chunk_ink": "#3A4659",
		"ink_primary": "#181E29",
	}
	for key in expected.keys():
		if str(palette.get(key, "")).to_upper() != str(expected[key]).to_upper():
			return false
	var ochre: Color = SynAxesThemeScript.color_override()
	if absf(ochre.r - 199.0 / 255.0) > 0.02:
		return false
	var frost: Color = SynAxesThemeScript.color_frost_fill()
	if absf(frost.a - 0.88) > 0.001:
		return false
	return true


func _test_theme_build() -> bool:
	var theme: Theme = SynAxesThemeScript.build_theme()
	if theme == null:
		return false
	if theme.get_stylebox("panel", "Panel") == null:
		return false
	var env: Environment = SynAxesThemeScript.make_daylight_environment()
	if env == null or env.background_mode != Environment.BG_COLOR:
		return false
	if absf(env.tonemap_exposure - 0.9) > 0.02:
		return false
	if absf(env.ambient_light_energy - 0.68) > 0.02:
		return false
	var mist: Color = SynAxesThemeScript.color_canvas_horizon()
	if absf(env.background_color.r - mist.r) > 0.02:
		return false
	return true


func _test_hud_controller_state() -> bool:
	var hud: Node = SandboxHudControllerScript.new()
	# Headless-safe: configure without building SubViewport lenses.
	var state: Dictionary = hud.get_state()
	if not state.has("drawer_open") or not state.has("inset_visible") or not state.has("popout_open"):
		return false
	if bool(state.get("drawer_open", true)):
		return false
	# Lens is opt-in — closed by default.
	if bool(state.get("inset_visible", true)):
		return false
	if not bool(state.get("headless", false)) and DisplayServer.get_name() == "headless":
		return false
	hud.set_drawer_open(true, false)
	if not bool(hud.get("drawer_open")):
		return false
	hud.set_drawer_open(false, false)
	if bool(hud.get("drawer_open")):
		return false
	# Pop-out must no-op cleanly in headless.
	hud.toggle_popout_lens()
	if bool(hud.get("popout_open")) and SynAxesThemeScript.is_headless_runtime():
		return false
	hud.free()
	return true


func _test_hud_layout_offsets() -> bool:
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.size = Vector2(1440, 900)
	root.add_child(host)
	var hud: Node = SandboxHudControllerScript.new()
	host.add_child(hud)
	hud.configure(host, null, null)
	hud.build_chrome()
	if bool(hud.get("drawer_open")):
		host.queue_free()
		return false
	# Lean chrome: no left rail; lens closed; filter is a top-bar popover.
	if host.find_child("NavPill", true, false) != null:
		host.queue_free()
		return false
	if host.find_child("CorpusFilterPill", true, false) != null:
		host.queue_free()
		return false
	if bool(hud.get("inset_visible")):
		host.queue_free()
		return false
	var status: PanelContainer = host.find_child("StatusPill", true, false)
	var inset: PanelContainer = host.find_child("LiveInsetLens", true, false)
	var bottom: PanelContainer = host.find_child("BottomStrip", true, false)
	var filter_pop: PanelContainer = host.find_child("CorpusFilterPopover", true, false) as PanelContainer
	var lens_toggle: Button = host.find_child("LensToggle", true, false) as Button
	var filter_toggle: Button = host.find_child("FilterToggle", true, false) as Button
	if status == null or inset == null or bottom == null or filter_pop == null:
		host.queue_free()
		return false
	if lens_toggle == null or filter_toggle == null:
		host.queue_free()
		return false
	if inset.visible or filter_pop.visible:
		host.queue_free()
		return false
	# Closed: status visible at top-right; Overton left-aligned; top bar clears status chip.
	if not status.visible:
		host.queue_free()
		return false
	if absf(status.offset_right + 16.0) > 0.5:
		host.queue_free()
		return false
	# Hidden inset still lays out with status reserve (16 + 280).
	if absf(inset.offset_right + 296.0) > 0.5:
		host.queue_free()
		return false
	var top_closed: PanelContainer = host.find_child("TopPill", true, false) as PanelContainer
	if top_closed == null or top_closed.offset_right > (1440.0 - 296.0 - 8.0) + 0.5:
		host.queue_free()
		return false
	if absf(bottom.offset_left - 16.0) > 0.5 or absf(bottom.anchor_left) > 0.001:
		host.queue_free()
		return false
	# Telemetry must not appear in the Overton bottom pill.
	hud.set_telemetry("• 8 closures · 3 chunks")
	hud.set_projection_readout(
		AxisProjectionScript.AXIS_T,
		AxisProjectionScript.AXIS_Y,
		AxisProjectionScript.PRESET_MULTIPLANE,
		"Overton · demo · depth 0 · T×Y"
	)
	var overton_label: Label = bottom.get_child(0) if bottom.get_child_count() > 0 else null
	if overton_label == null or str(overton_label.text).find("8 closures") >= 0:
		host.queue_free()
		return false
	var drawer_toggle: Button = host.find_child("DrawerToggle", true, false) as Button
	if drawer_toggle == null or not drawer_toggle.visible:
		host.queue_free()
		return false
	hud.set_drawer_open(true, false)
	# Open: status + edge toggle hidden; inset layout still clears the inspector card.
	if status.visible:
		host.queue_free()
		return false
	if drawer_toggle.visible:
		host.queue_free()
		return false
	# Default span 340 → right_pad = 16 + 340 + 28
	if absf(inset.offset_right + 384.0) > 0.5:
		host.queue_free()
		return false
	# Live Inspector content (~393px at 1440×900) must drive clearance + top bar clamp.
	hud.set_inspector_span(393.0)
	if absf(float(hud.call("get_inspector_span")) - 393.0) > 0.5:
		host.queue_free()
		return false
	if absf(inset.offset_right + 437.0) > 0.5:  # 16 + 393 + 28
		host.queue_free()
		return false
	var top_pill: PanelContainer = host.find_child("TopPill", true, false) as PanelContainer
	if top_pill == null:
		host.queue_free()
		return false
	# Top bar must stay left of the inspector clearance (1440 - 437 - 8 = 995).
	if top_pill.offset_right > 995.0 + 0.5:
		host.queue_free()
		return false
	if absf(bottom.offset_left - 16.0) > 0.5:
		host.queue_free()
		return false
	# Opt-in lens: opening enables UPDATE_ALWAYS; closing disables GPU work.
	hud.set_inset_visible(true)
	if not bool(hud.get("inset_visible")) and not SynAxesThemeScript.is_headless_runtime():
		host.queue_free()
		return false
	hud.set_inset_visible(false)
	if bool(hud.get("inset_visible")):
		host.queue_free()
		return false
	# TextEdit Nordic paper style is light with dark ink.
	var te_style: StyleBoxFlat = SynAxesThemeScript.make_text_edit_style()
	if te_style.bg_color.v < 0.9:
		host.queue_free()
		return false
	host.queue_free()
	return true


func _test_projection_depth_bounds() -> bool:
	var pairs: Array = AxisProjectionScript.all_unordered_pairs()
	if pairs.size() != 6:
		return false
	var extremes := [
		{"t": -1.0, "y": -1.0, "z": 0.0, "w": 0.0},
		{"t": 1.0, "y": 1.0, "z": 1.0, "w": 1.0},
		{"t": 0.2, "y": -0.3, "z": 0.22, "w": 0.94, "w_provisional": 0.76, "override_delta": 0.18},
	]
	for pair_any in pairs:
		var pair: Dictionary = pair_any
		var h: String = str(pair.get("h_axis", ""))
		var v: String = str(pair.get("v_axis", ""))
		for values_any in extremes:
			var values: Dictionary = values_any
			var projected: Dictionary = AxisProjectionScript.project(values, h, v)
			var pos: Vector3 = projected.get("position", Vector3.ZERO)
			if absf(pos.x) > AxisProjectionScript.SPAN_H + 0.5:
				return false
			if absf(pos.y) > AxisProjectionScript.SPAN_V + 0.5:
				return false
			if absf(pos.z) > AxisProjectionScript.DEPTH_CLAMP + 0.25:
				return false
			# W×Z specifically: spheres must not recede into depth.
			if h == AxisProjectionScript.AXIS_W and v == AxisProjectionScript.AXIS_Z:
				if absf(pos.z) > 0.55:
					return false
	return true
