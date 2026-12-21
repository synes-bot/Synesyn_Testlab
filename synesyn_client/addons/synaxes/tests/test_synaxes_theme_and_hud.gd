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
	failures += _expect(_test_projection_depth_bounds(), "all 6 pairs depth frustum bounds")
	if failures == 0:
		print("PASS: test_synaxes_theme_and_hud (%d checks)" % 4)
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
		"canvas_zenith": "#F7F8FA",
		"canvas_horizon": "#EEF1F6",
		"ink_primary": "#181E29",
	}
	for key in expected.keys():
		if str(palette.get(key, "")).to_upper() != str(expected[key]).to_upper():
			return false
	var ochre: Color = SynAxesThemeScript.color_override()
	if absf(ochre.r - 199.0 / 255.0) > 0.02:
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
	return true


func _test_hud_controller_state() -> bool:
	var hud: Node = SandboxHudControllerScript.new()
	# Headless-safe: configure without building SubViewport lenses.
	var state: Dictionary = hud.get_state()
	if not state.has("drawer_open") or not state.has("inset_visible") or not state.has("popout_open"):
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
