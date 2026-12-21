extends SceneTree
## Headless invariants for MultiplaneCameraRig + ChunkAggregator (Phase 2).

const MultiplaneCameraRigScript = preload(
	"res://addons/synaxes/scripts/pattern_space/multiplane_camera_rig.gd"
)
const ChunkAggregatorScript = preload(
	"res://addons/synaxes/scripts/pattern_space/chunk_aggregator.gd"
)
const WeightVectorEngineScript = preload(
	"res://addons/synaxes/scripts/pattern_space/weight_vector_engine.gd"
)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: int = 0
	failures += _expect(_test_z_mapping_and_hysteresis(), "z mapping + hysteresis")
	failures += _expect(_test_cdcp_four_entity_ceiling(), "CDCP four-entity ceiling")
	failures += _expect(_test_hard_excluded_quarantine(), "hard-excluded quarantine")
	failures += _expect(_test_drill_down_target(), "drill-down target")
	if failures == 0:
		print("PASS: test_multiplane_chunking (%d checks)" % 4)
		quit(0)
	else:
		printerr("FAIL: test_multiplane_chunking (%d failures)" % failures)
		quit(1)


func _expect(ok: bool, label: String) -> int:
	if ok:
		print("  ok — ", label)
		return 0
	printerr("  FAIL — ", label)
	return 1


func _test_z_mapping_and_hysteresis() -> bool:
	var rig: RefCounted = MultiplaneCameraRigScript.new()
	rig.configure(5, 0.08)
	rig.set_z_scale(0.0)
	var singular: Dictionary = rig.continuous_to_discrete()
	if str(singular.get("pole", "")) != "Singular":
		return false
	# z=0 => u = K => highest plane index (Singular near-field)
	if int(rig.snap_plane_index) != 4:
		return false
	rig.set_z_scale(1.0)
	if str(rig.continuous_to_discrete().get("pole", "")) != "Manifold":
		return false
	if int(rig.snap_plane_index) != 0:
		return false
	if not rig.should_salience_bleed(0.85, 1):
		return false
	if rig.should_salience_bleed(0.2, 1):
		return false
	return true


func _weight_item(cid: String, magnitude: float, excluded: bool = false, human: bool = false) -> Dictionary:
	return {
		"closure_id": cid,
		"visual_state": "hard_excluded" if excluded else ("human_ascribed" if human else "provisional"),
		"can_override": not excluded,
		"provisional": {
			"magnitude": magnitude,
			"dominant_factor": "relational",
			"synthesis_eligible": not excluded,
		},
		"effective": {
			"magnitude": 0.0 if excluded else magnitude,
			"has_human_override": human,
		},
	}


func _test_cdcp_four_entity_ceiling() -> bool:
	var items: Array = []
	for i in range(9):
		items.append(_weight_item("clo_%d" % i, 0.9 - float(i) * 0.08, false, i == 0))
	var frame: Dictionary = ChunkAggregatorScript.aggregate_focus_frame(items)
	var entities: Array = frame.get("entities", [])
	if entities.size() > 4:
		return false
	if not bool(frame.get("chunked", false)):
		return false
	if int(frame.get("total_synthesis", 0)) != 9:
		return false
	return true


func _test_hard_excluded_quarantine() -> bool:
	var items: Array = [
		_weight_item("clo_a", 0.9),
		_weight_item("clo_b", 0.8),
		_weight_item("clo_x", 0.95, true),
	]
	var hidden: Dictionary = ChunkAggregatorScript.aggregate_focus_frame(items, [], [], [], false)
	if int(hidden.get("total_synthesis", -1)) != 2:
		return false
	if int(hidden.get("quarantined_count", -1)) != 0:
		return false
	var shown: Dictionary = ChunkAggregatorScript.aggregate_focus_frame(items, [], [], [], true)
	if int(shown.get("quarantined_count", -1)) != 1:
		return false
	return true


func _test_drill_down_target() -> bool:
	var entity := {
		"is_singular": false,
		"prefix_row": [1],
		"prefix_col": [2],
		"closure_id": "",
	}
	var target: Dictionary = ChunkAggregatorScript.drill_down_target(entity, 0.7)
	if float(target.get("target_z", 1.0)) >= 0.7:
		return false
	if int(target.get("prefix_row", [])[0]) != 1:
		return false
	var singular := {"is_singular": true, "closure_id": "clo_1", "prefix_row": [], "prefix_col": []}
	var near: Dictionary = ChunkAggregatorScript.drill_down_target(singular, 0.4)
	if absf(float(near.get("target_z", 1.0))) > 0.001:
		return false
	return true
