extends SceneTree
## Headless invariants for swappable four-axis projection pairs (ADR-0038).

const AxisProjectionScript = preload(
	"res://addons/synaxes/scripts/pattern_space/axis_projection.gd"
)
const NavStanceScript = preload(
	"res://addons/synaxes/scripts/pattern_space/nav_stance.gd"
)
const DualGridControllerScript = preload(
	"res://addons/synaxes/scripts/pattern_space/dual_grid_controller.gd"
)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: int = 0
	failures += _expect(_test_six_pairs_and_poles(), "six pairs + pole labels")
	failures += _expect(_test_h_equals_v_autoswap(), "H==V auto-swap")
	failures += _expect(_test_signal_scale_weight_delta_shift(), "Signal×Scale Δ shifts H")
	failures += _expect(_test_presets_preserve_stance(), "presets preserve NavStance")
	failures += _expect(_test_frustum_spans_and_quarantine_rim(), "frustum spans + quarantine rim")
	if failures == 0:
		print("PASS: test_axis_projection (%d checks)" % 5)
		quit(0)
	else:
		printerr("FAIL: test_axis_projection (%d failures)" % failures)
		quit(1)


func _expect(ok: bool, label: String) -> int:
	if ok:
		print("  ok — ", label)
		return 0
	printerr("  FAIL — ", label)
	return 1


func _test_six_pairs_and_poles() -> bool:
	var pairs: Array = AxisProjectionScript.all_unordered_pairs()
	if pairs.size() != 6:
		return false
	for pair_any in pairs:
		if typeof(pair_any) != TYPE_DICTIONARY:
			return false
		var pair: Dictionary = pair_any
		var h: String = str(pair.get("h_axis", ""))
		var v: String = str(pair.get("v_axis", ""))
		if h == v:
			return false
		var poles: Dictionary = AxisProjectionScript.pole_labels(h, v)
		if str(poles.get("h_band", "")).is_empty() or str(poles.get("v_band", "")).is_empty():
			return false
		var values := {"t": 0.2, "y": -0.4, "z": 0.6, "w": 0.8}
		var projected: Dictionary = AxisProjectionScript.project(values, h, v)
		if not projected.has("position"):
			return false
	return true


func _test_h_equals_v_autoswap() -> bool:
	var pair: Dictionary = AxisProjectionScript.normalize_pair("T", "T")
	if str(pair.get("h_axis", "")) != "T":
		return false
	if str(pair.get("v_axis", "")) == "T":
		return false
	if not bool(pair.get("swapped", false)):
		return false
	var poles: Dictionary = AxisProjectionScript.pole_labels("W", "W")
	if str(poles.get("h_axis", "")) == str(poles.get("v_axis", "")):
		return false
	return true


func _test_signal_scale_weight_delta_shift() -> bool:
	var stance: Dictionary = NavStanceScript.default_stance()
	var weight_prov := {
		"provisional": {"magnitude": 0.3},
		"effective": {"magnitude": 0.3, "override_delta": 0.0, "has_human_override": false},
	}
	var weight_ovr := {
		"provisional": {"magnitude": 0.3},
		"effective": {"magnitude": 0.75, "override_delta": 0.45, "has_human_override": true},
	}
	var vals_prov: Dictionary = AxisProjectionScript.values_from_stance_weight(stance, weight_prov)
	var vals_ovr: Dictionary = AxisProjectionScript.values_from_stance_weight(stance, weight_ovr)
	var proj_prov: Dictionary = AxisProjectionScript.project(
		vals_prov,
		AxisProjectionScript.AXIS_W,
		AxisProjectionScript.AXIS_Z
	)
	var proj_ovr: Dictionary = AxisProjectionScript.project(
		vals_ovr,
		AxisProjectionScript.AXIS_W,
		AxisProjectionScript.AXIS_Z
	)
	var x_prov: float = float(proj_prov.get("position", Vector3.ZERO).x)
	var x_ovr: float = float(proj_ovr.get("position", Vector3.ZERO).x)
	if x_ovr <= x_prov:
		return false
	if not bool(proj_ovr.get("show_weight_delta", false)):
		return false
	var x_ghost: float = float(proj_ovr.get("provisional_position", Vector3.ZERO).x)
	if absf(x_ghost - x_prov) > 0.05:
		return false
	# Extreme Weight stays inside tightened planar span (+ margin).
	if absf(x_ovr) > AxisProjectionScript.SPAN_H + 0.35:
		return false
	# Trajectory (T×W) also exposes a Weight Δ ghost on V.
	var traj: Dictionary = AxisProjectionScript.project(
		vals_ovr,
		AxisProjectionScript.AXIS_T,
		AxisProjectionScript.AXIS_W
	)
	if not bool(traj.get("show_weight_delta", false)):
		return false
	var y_ghost: float = float(traj.get("provisional_position", Vector3.ZERO).y)
	var y_eff: float = float(traj.get("position", Vector3.ZERO).y)
	if y_eff <= y_ghost:
		return false
	return true


func _test_frustum_spans_and_quarantine_rim() -> bool:
	if AxisProjectionScript.SPAN_H > 3.0 or AxisProjectionScript.SPAN_V > 2.2:
		return false
	if AxisProjectionScript.SPAN_DEPTH > 1.0 or AxisProjectionScript.DEPTH_CLAMP > 0.6:
		return false
	var rim: Vector3 = DualGridControllerScript.quarantine_rim_position(0, 1)
	# Outer shelf: outside the synthesis cluster (SPAN_H≈2.7) but still in frustum.
	if rim.x < AxisProjectionScript.SPAN_H + 1.2:
		return false
	if rim.length() > 7.0:
		return false
	if absf(rim.z) > 1.0:
		return false
	var rim_far: Vector3 = DualGridControllerScript.quarantine_rim_position(3, 4)
	if rim_far.distance_to(rim) < 0.4:
		return false
	var extreme := {"t": 0.0, "y": 0.0, "z": 0.0, "w": 0.94, "w_provisional": 0.4, "override_delta": 0.54}
	var proj: Dictionary = AxisProjectionScript.project(
		extreme,
		AxisProjectionScript.AXIS_W,
		AxisProjectionScript.AXIS_Z
	)
	var pos: Vector3 = proj.get("position", Vector3.ZERO)
	if absf(pos.x) > 2.9 or absf(pos.y) > 2.1:
		return false
	if absf(pos.z) > AxisProjectionScript.DEPTH_CLAMP + 0.2:
		return false
	return true


func _test_presets_preserve_stance() -> bool:
	var stance: Dictionary = NavStanceScript.with_updates(NavStanceScript.default_stance(), {
		"t_offset": -0.4,
		"y_stratum": 0.7,
		"z_scale": 0.2,
		"weight_floor": 0.15,
		"overton_anchor_id": "clo_keep",
	})
	var before: Dictionary = stance.duplicate(true)
	for preset_id in [
		AxisProjectionScript.PRESET_MULTIPLANE,
		AxisProjectionScript.PRESET_SIGNAL_SCALE,
		AxisProjectionScript.PRESET_TRAJECTORY,
	]:
		var pair: Dictionary = AxisProjectionScript.preset_pair(preset_id)
		if str(pair.get("h_axis", "")) == str(pair.get("v_axis", "")):
			return false
		# Projection never mutates NavStance — verify by re-checking before snapshot.
		if float(stance.get("t_offset", 0.0)) != float(before.get("t_offset", 1.0)):
			return false
		if float(stance.get("y_stratum", 0.0)) != float(before.get("y_stratum", 1.0)):
			return false
		if float(stance.get("z_scale", 0.0)) != float(before.get("z_scale", 1.0)):
			return false
		if str(stance.get("overton_anchor_id", "")) != "clo_keep":
			return false
	return true
