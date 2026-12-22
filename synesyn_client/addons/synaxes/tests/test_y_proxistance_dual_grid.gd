extends SceneTree
## Headless invariants for Y stratification, Proxistance, dual-grid (Phase 4 / ADR-0038).

const NavStanceScript = preload(
	"res://addons/synaxes/scripts/pattern_space/nav_stance.gd"
)
const YAxisStratifierScript = preload(
	"res://addons/synaxes/scripts/pattern_space/y_axis_stratifier.gd"
)
const ProxistanceOperatorScript = preload(
	"res://addons/synaxes/scripts/pattern_space/proxistance_operator.gd"
)
const DualGridControllerScript = preload(
	"res://addons/synaxes/scripts/pattern_space/dual_grid_controller.gd"
)
const ClosureOrientationScript = preload(
	"res://addons/synesyn_core/scripts/closure_orientation.gd"
)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: int = 0
	failures += _expect(_test_quadrants_from_closure_orientation(), "quadrants from ClosureOrientation")
	failures += _expect(_test_lineage_never_negative_depth(), "lineage never negative depth")
	failures += _expect(_test_proxistance_gestures(), "proxistance gestures")
	failures += _expect(_test_dual_grid_tension(), "dual-grid tension vectors")
	if failures == 0:
		print("PASS: test_y_proxistance_dual_grid (%d checks)" % 4)
		quit(0)
	else:
		printerr("FAIL: test_y_proxistance_dual_grid (%d failures)" % failures)
		quit(1)


func _expect(ok: bool, label: String) -> int:
	if ok:
		print("  ok — ", label)
		return 0
	printerr("  FAIL — ", label)
	return 1


func _test_quadrants_from_closure_orientation() -> bool:
	if ClosureOrientationScript.MAP_VERSION != "closure-map-2026-08":
		return false
	var a: Dictionary = YAxisStratifierScript.canonical_quadrant_meta("A")
	var c: Dictionary = YAxisStratifierScript.canonical_quadrant_meta("C")
	if str(a.get("stratum", "")) != YAxisStratifierScript.STRATUM_DISTAL:
		return false
	if float(a.get("y", 0.0)) <= 0.0:
		return false
	if str(c.get("stratum", "")) != YAxisStratifierScript.STRATUM_DEEP:
		return false
	if float(c.get("y", 0.0)) >= 0.0:
		return false
	if str(a.get("label", "")) != str(ClosureOrientationScript.LABEL_BY_QUADRANT.get("A", "")):
		return false
	# Untagged rests on horizon.
	if absf(YAxisStratifierScript.y_from_quadrant("")) > 0.001:
		return false
	return true


func _test_lineage_never_negative_depth() -> bool:
	var req: Dictionary = YAxisStratifierScript.lineage_request(
		[0, 1],
		[1, 0],
		{"lexicon": "ifa_odu", "family": "primary", "depth": 3},
		true
	)
	if int(req.get("depth", -1)) < 0:
		return false
	# Even if caller passes negative, request clamps.
	var bad: Dictionary = YAxisStratifierScript.lineage_request(
		[0],
		[1],
		{"depth": -5},
		false
	)
	if int(bad.get("depth", -1)) < 0:
		return false
	return true


func _test_proxistance_gestures() -> bool:
	var stance: Dictionary = NavStanceScript.default_stance()
	stance = ProxistanceOperatorScript.dolly_zoom(stance, -0.2, 0.3)
	if float(stance.get("z_scale", 1.0)) >= 0.55:
		return false
	if absf(float(stance.get("weight_floor", 0.0)) - 0.3) > 0.001:
		return false
	var osc: Dictionary = ProxistanceOperatorScript.oscillate_start(stance, true)
	if float(osc.get("y_stratum", 0.0)) >= 0.0:
		return false
	if ProxistanceOperatorScript.active_gesture(osc) != ProxistanceOperatorScript.GESTURE_OSCILLATE:
		return false
	var released: Dictionary = ProxistanceOperatorScript.oscillate_release(osc)
	if absf(float(released.get("y_stratum", 1.0)) - float(stance.get("y_stratum", 0.0))) > 0.001:
		return false
	var committed: Dictionary = ProxistanceOperatorScript.recontextualise_commit_updates(
		stance, "clo_new", "fp_x", 2
	)
	if str(committed.get("overton_anchor_id", "")) != "clo_new":
		return false
	if absf(float(committed.get("t_offset", 1.0))) > 0.001:
		return false
	var reframed: Dictionary = ProxistanceOperatorScript.reframe_significance(stance, 0.9)
	if absf(float(reframed.get("weight_floor", 0.0)) - 0.9) > 0.001:
		return false
	return true


func _test_dual_grid_tension() -> bool:
	var stance: Dictionary = NavStanceScript.default_stance()
	stance = DualGridControllerScript.cycle_grid_mode(stance)
	if str(stance.get("grid_mode", "")) != NavStanceScript.GRID_PATTERN_SPACE_XYZ:
		return false
	stance = DualGridControllerScript.cycle_grid_mode(stance)
	if str(stance.get("grid_mode", "")) != NavStanceScript.GRID_DUAL_TENSION:
		return false
	var cm_a := Vector3(-4.0, 3.0, 0.0)
	var cm_b := Vector3(4.0, -3.0, 0.0)
	var xyz_a := Vector3(0.1, 0.1, 0.0)
	var xyz_b := Vector3(0.2, 0.15, 0.0)
	var nodes: Array = [
		{"closure_id": "a", "closure_map_pos": cm_a, "pattern_xyz_pos": xyz_a, "weight_magnitude": 0.9, "quadrant": "A"},
		{"closure_id": "b", "closure_map_pos": cm_b, "pattern_xyz_pos": xyz_b, "weight_magnitude": 0.85, "quadrant": "C"},
	]
	var tensions: Array = DualGridControllerScript.compute_tension_vectors(nodes)
	if tensions.is_empty():
		return false
	var kind: String = str(tensions[0].get("kind", ""))
	if kind != DualGridControllerScript.TENSION_SEMANTIC_CLOSE_STANCE_DISTANT:
		return false
	# Morph keeps both coordinate sets intact.
	var mid: Vector3 = DualGridControllerScript.morph_position(cm_a, xyz_a, NavStanceScript.GRID_DUAL_TENSION, 0.5)
	if mid.is_equal_approx(cm_a) or mid.is_equal_approx(xyz_a):
		return false
	return true
