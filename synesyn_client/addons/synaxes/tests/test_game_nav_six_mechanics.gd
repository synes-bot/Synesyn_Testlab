extends SceneTree
## Headless test-drive & attribution reconstructability verification for the
## revised 6-mechanic SynAxes navigation & sensemaking prototype on the
## Forward Remembrance corpus (5 admissible closures + 1 excluded noise item).

const AxisProjectionScript = preload(
	"res://addons/synaxes/scripts/pattern_space/axis_projection.gd"
)
const WeightVectorEngineScript = preload(
	"res://addons/synaxes/scripts/pattern_space/weight_vector_engine.gd"
)
const GameNavPrototypeScript = preload(
	"res://addons/synaxes/scripts/pattern_space/game_nav_prototype.gd"
)

const TEMP_MEMORY_PATH := "/tmp/synaxes_proto_session_memory_test.json"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: int = 0
	failures += _expect(await _test_0_mass_pull_cut(), "0) Mass-sensitive camera pull is completely removed")
	failures += _expect(await _test_1_directional_snap(), "1) Directional axis-encoded snap transitions (0.000 settle drift)")
	failures += _expect(await _test_2_hover_brighten_and_delta_thrum(), "2) Provenance brightening on hover & delta-only thrumming")
	failures += _expect(await _test_3_epistemic_checkpointing(), "3) Non-coercive epistemic checkpointing")
	failures += _expect(await _test_4_two_closure_comparison_pin(), "4) Two-closure comparison pin (M, P/A/R, Δ, sources)")
	failures += _expect(await _test_5_rewindable_breadcrumbs(), "5) Rewindable navigation & edit breadcrumb trail")
	failures += _expect(await _test_6_cross_session_memory(), "6) Cross-session memory (past vs current attributions + restore)")

	if FileAccess.file_exists(TEMP_MEMORY_PATH):
		DirAccess.remove_absolute(TEMP_MEMORY_PATH)

	if failures == 0:
		print("PASS: test_game_nav_six_mechanics (7/7 suites)")
		quit(0)
	else:
		printerr("FAIL: test_game_nav_six_mechanics (%d failures)" % failures)
		quit(1)


func _expect(ok: bool, label: String) -> int:
	if ok:
		print("  PASS — ", label)
		return 0
	printerr("  FAIL — ", label)
	return 1


func _forward_remembrance_corpus() -> Array:
	return [
		{
			"schema": "stfx.closure_signals.v1",
			"closure_id": "clo_fr_utopia_as_procedure",
			"content_hash": "sha256:fr_utopia",
			"provenance_signals": {
				"chain_complete": true,
				"human_committed": true,
				"created_at": "2026-05-10T10:00:00Z",
				"verified_source_hash_count": 3,
				"resolved_source_ids": ["src_fr_portfolio_may2026", "src_flusser_apparatus"],
				"missing_source_ids": [],
			},
			"admissibility_signals": {
				"verdict": "admissible",
				"excluded_sources": [],
				"leakage": 0.0,
				"provably_faithful": true,
			},
			"relational_signals": {
				"connected_closure_ids": ["clo_fr_remembering_forward", "clo_fr_apparatus_unrealised"],
				"shared_source_closure_ids": ["clo_fr_remembering_forward"],
				"connected_chunk_ids": ["ch_fr_01"],
				"connected_memory_ids": [],
				"outbound": [{"from": "clo_fr_utopia_as_procedure", "to": "clo_fr_remembering_forward", "type": "builds_on"}],
				"inbound": [{"from": "clo_fr_apparatus_unrealised", "to": "clo_fr_utopia_as_procedure", "type": "informs"}],
				"out_degree": 1,
				"in_degree": 1,
			},
			"ascription_summary": {"count": 0},
		},
		{
			"schema": "stfx.closure_signals.v1",
			"closure_id": "clo_fr_remembering_forward",
			"content_hash": "sha256:fr_rem_fwd",
			"provenance_signals": {
				"chain_complete": true,
				"human_committed": true,
				"created_at": "2024-03-14T10:00:00Z",
				"verified_source_hash_count": 2,
				"resolved_source_ids": ["src_fr_portfolio_may2026", "src_fr_latent_walks"],
				"missing_source_ids": [],
			},
			"admissibility_signals": {
				"verdict": "admissible",
				"excluded_sources": [],
				"leakage": 0.0,
				"provably_faithful": true,
			},
			"relational_signals": {
				"connected_closure_ids": ["clo_fr_utopia_as_procedure"],
				"shared_source_closure_ids": ["clo_fr_utopia_as_procedure"],
				"connected_chunk_ids": ["ch_fr_01"],
				"connected_memory_ids": [],
				"outbound": [],
				"inbound": [{"from": "clo_fr_utopia_as_procedure", "to": "clo_fr_remembering_forward", "type": "builds_on"}],
				"out_degree": 0,
				"in_degree": 1,
			},
			"ascription_summary": {"count": 0},
		},
		{
			"schema": "stfx.closure_signals.v1",
			"closure_id": "clo_fr_apparatus_unrealised",
			"content_hash": "sha256:fr_apparatus",
			"provenance_signals": {
				"chain_complete": true,
				"human_committed": false,
				"created_at": "2024-09-02T10:00:00Z",
				"verified_source_hash_count": 1,
				"resolved_source_ids": ["src_flusser_apparatus"],
				"missing_source_ids": [],
			},
			"admissibility_signals": {
				"verdict": "admissible",
				"excluded_sources": [],
				"leakage": 0.05,
				"provably_faithful": true,
			},
			"relational_signals": {
				"connected_closure_ids": ["clo_fr_utopia_as_procedure"],
				"shared_source_closure_ids": [],
				"connected_chunk_ids": [],
				"connected_memory_ids": [],
				"outbound": [{"from": "clo_fr_apparatus_unrealised", "to": "clo_fr_utopia_as_procedure", "type": "informs"}],
				"inbound": [],
				"out_degree": 1,
				"in_degree": 0,
			},
			"ascription_summary": {"count": 0},
		},
		{
			"schema": "stfx.closure_signals.v1",
			"closure_id": "clo_fr_notation_as_score",
			"content_hash": "sha256:fr_notation",
			"provenance_signals": {
				"chain_complete": true,
				"human_committed": false,
				"created_at": "2025-10-20T10:00:00Z",
				"verified_source_hash_count": 1,
				"resolved_source_ids": ["src_notation_notes"],
				"missing_source_ids": [],
			},
			"admissibility_signals": {
				"verdict": "admissible",
				"excluded_sources": [],
				"leakage": 0.1,
				"provably_faithful": true,
			},
			"relational_signals": {
				"connected_closure_ids": [],
				"shared_source_closure_ids": [],
				"connected_chunk_ids": [],
				"connected_memory_ids": [],
				"outbound": [],
				"inbound": [],
				"out_degree": 0,
				"in_degree": 0,
			},
			"ascription_summary": {"count": 0},
		},
		{
			"schema": "stfx.closure_signals.v1",
			"closure_id": "clo_fr_archival_futural_faces",
			"content_hash": "sha256:fr_faces",
			"provenance_signals": {
				"chain_complete": false,
				"human_committed": false,
				"created_at": "2026-04-18T10:00:00Z",
				"verified_source_hash_count": 0,
				"resolved_source_ids": ["src_faces_sketch"],
				"missing_source_ids": ["src_missing_archive_01"],
			},
			"admissibility_signals": {
				"verdict": "admissible",
				"excluded_sources": [],
				"leakage": 0.15,
				"provably_faithful": false,
			},
			"relational_signals": {
				"connected_closure_ids": [],
				"shared_source_closure_ids": [],
				"connected_chunk_ids": [],
				"connected_memory_ids": [],
				"outbound": [],
				"inbound": [],
				"out_degree": 0,
				"in_degree": 0,
			},
			"ascription_summary": {"count": 0},
		},
		{
			"schema": "stfx.closure_signals.v1",
			"closure_id": "clo_noise_prompt_pack_utopias",
			"content_hash": "sha256:noise_prompt",
			"provenance_signals": {
				"chain_complete": true,
				"human_committed": false,
				"created_at": "2026-12-01T10:00:00Z",
				"verified_source_hash_count": 1,
				"resolved_source_ids": ["src_noise_prompt"],
				"missing_source_ids": [],
			},
			"admissibility_signals": {
				"verdict": "excluded",
				"excluded_sources": ["ADM_FORBIDDEN_PRODUCED_BY_PREFIX"],
				"leakage": 1.0,
				"provably_faithful": false,
			},
			"relational_signals": {
				"connected_closure_ids": [],
				"shared_source_closure_ids": [],
				"connected_chunk_ids": [],
				"connected_memory_ids": [],
				"outbound": [],
				"inbound": [],
				"out_degree": 0,
				"in_degree": 0,
			},
			"ascription_summary": {"count": 0},
		},
	]


func _spawn_sandbox() -> Node:
	var packed: PackedScene = load("res://addons/synaxes/scenes/weight_axis_sandbox.tscn") as PackedScene
	var sb: Node = packed.instantiate()
	sb.set("auto_connect_hub", false)
	root.add_child(sb)
	await process_frame
	sb.call("bind_hub", null)
	await sb.call("apply_signal_fixtures", _forward_remembrance_corpus(), {}, true)
	await process_frame
	return sb


func _snapshot_admissible_positions(sb: Node) -> Dictionary:
	var out: Dictionary = {}
	var nodes: Dictionary = sb.get("_visual_nodes")
	for key_any in nodes.keys():
		var k: String = String(key_any)
		if k.begins_with("excluded_") or k.begins_with("bleed_") or k.begins_with("Chunk_"):
			continue
		var n: Node3D = nodes[key_any]
		if n != null and is_instance_valid(n):
			out[k] = n.position
	return out


func _max_pos_drift(a: Dictionary, b: Dictionary) -> float:
	var max_d: float = 0.0
	for k in a.keys():
		if b.has(k):
			var va: Vector3 = a[k]
			var vb: Vector3 = b[k]
			max_d = maxf(max_d, va.distance_to(vb))
	return max_d


func _step_until_settled(sb: Node, steps: int = 30, dt: float = 0.02) -> void:
	for _i in range(steps):
		sb.call("_process", dt)


func _test_0_mass_pull_cut() -> bool:
	var sb: Node = await _spawn_sandbox()
	var proto: RefCounted = sb.call("get_game_nav_prototype")
	var has_mass_prop: bool = ("mass_sensitive_nav_enabled" in proto)
	var has_mass_method: bool = sb.has_method("set_mass_sensitive_nav_enabled")
	var pose: Dictionary = sb.call("get_camera_pose")
	var target: Vector3 = pose.get("target", Vector3.ZERO)
	var expected_target: Vector3 = sb.call("_baseline_camera_target")
	var pose_err: float = target.distance_to(expected_target)
	print("    [M0] mass_prop=%s mass_method=%s baseline_cam_target_err=%.6f" % [has_mass_prop, has_mass_method, pose_err])
	sb.queue_free()
	return (not has_mass_prop) and (not has_mass_method) and pose_err < 0.00001


func _test_1_directional_snap() -> bool:
	var sb: Node = await _spawn_sandbox()
	var proto: RefCounted = sb.call("get_game_nav_prototype")

	# Test A: Dual switch T×Y -> W×Z (Z enters -> dominant Z depth snap)
	sb.call("apply_projection_preset", AxisProjectionScript.PRESET_SIGNAL_SCALE, false)
	var snap_wz: Dictionary = proto.get_snap_state()
	sb.call("_process", 0.12)
	var mid_cam_wz: Vector3 = proto.sample_snap_camera_offset(float(sb.get("_proj_blend")))
	var z_ratio_wz: float = absf(mid_cam_wz.z) / maxf(mid_cam_wz.length(), 0.0001)
	_step_until_settled(sb)
	var settled_wz: Dictionary = _snapshot_admissible_positions(sb)
	var settled_cam_wz: Dictionary = sb.call("get_camera_pose")
	sb.call("apply_projection_preset", AxisProjectionScript.PRESET_SIGNAL_SCALE, true)
	var analytical_wz: Dictionary = _snapshot_admissible_positions(sb)
	var drift_wz: float = _max_pos_drift(settled_wz, analytical_wz)
	var cam_t_wz: Vector3 = settled_cam_wz["target"]
	var cam_drift_wz: float = cam_t_wz.distance_to(sb.call("_baseline_camera_target"))

	# Test B: Dual switch W×Z -> T×Y (Y enters -> dominant Y vertical snap)
	sb.call("apply_projection_preset", AxisProjectionScript.PRESET_MULTIPLANE, false)
	var snap_ty: Dictionary = proto.get_snap_state()
	sb.call("_process", 0.12)
	var mid_cam_ty: Vector3 = proto.sample_snap_camera_offset(float(sb.get("_proj_blend")))
	var y_ratio_ty: float = absf(mid_cam_ty.y) / maxf(mid_cam_ty.length(), 0.0001)
	_step_until_settled(sb)
	var settled_ty: Dictionary = _snapshot_admissible_positions(sb)
	sb.call("apply_projection_preset", AxisProjectionScript.PRESET_MULTIPLANE, true)
	var analytical_ty: Dictionary = _snapshot_admissible_positions(sb)
	var drift_ty: float = _max_pos_drift(settled_ty, analytical_ty)

	# Test C: Single-axis switches T×Y -> T×Z (pure Z), T×Z -> T×Y (pure Y), T×Y -> W×Y (pure X)
	sb.call("set_projection", "T", "Z", false)
	var single_z: String = str(proto.get_snap_state().get("dominant_axis", ""))
	_step_until_settled(sb)
	sb.call("set_projection", "T", "Y", false)
	var single_y: String = str(proto.get_snap_state().get("dominant_axis", ""))
	_step_until_settled(sb)
	sb.call("set_projection", "W", "Y", false)
	var single_x: String = str(proto.get_snap_state().get("dominant_axis", ""))
	_step_until_settled(sb)

	print("    [M1] T×Y->W×Z dom=%s z_ratio=%.3f node_drift=%.6f cam_drift=%.6f | W×Z->T×Y dom=%s y_ratio=%.3f node_drift=%.6f | single(Z/Y/X)=%s/%s/%s" % [
		snap_wz["dominant_axis"], z_ratio_wz, drift_wz, cam_drift_wz,
		snap_ty["dominant_axis"], y_ratio_ty, drift_ty,
		single_z, single_y, single_x
	])
	sb.queue_free()
	return (
		snap_wz["dominant_axis"] == "Z" and z_ratio_wz > 0.90
		and snap_ty["dominant_axis"] == "Y" and y_ratio_ty > 0.90
		and single_z == "Z" and single_y == "Y" and single_x == "X"
		and drift_wz < 0.00001 and drift_ty < 0.00001 and cam_drift_wz < 0.00001
	)


func _test_2_hover_brighten_and_delta_thrum() -> bool:
	var sb: Node = await _spawn_sandbox()
	var pos_before: Dictionary = _snapshot_admissible_positions(sb)

	var idle_fb: Dictionary = sb.call("get_closure_feedback", "clo_fr_utopia_as_procedure")
	var hover_fb: Dictionary = sb.call("set_hovered_closure", "clo_fr_utopia_as_procedure")
	var uncomm_fb: Dictionary = sb.call("set_pending_edit_magnitude", "clo_fr_utopia_as_procedure", 0.96)
	var payload: Dictionary = WeightVectorEngineScript.build_override_payload(0.96, {}, WeightVectorEngineScript.MODE_HUMAN_OVERRIDE)
	await sb.call("_commit_ascription", "clo_fr_utopia_as_procedure", WeightVectorEngineScript.KIND_WEIGHT_OVERRIDE, payload, "Anchor test")
	var post_commit_fb: Dictionary = sb.call("get_closure_feedback", "clo_fr_utopia_as_procedure")
	var broken_fb: Dictionary = sb.call("set_hovered_closure", "clo_fr_archival_futural_faces")

	var pos_after: Dictionary = _snapshot_admissible_positions(sb)
	var drift: float = _max_pos_drift(pos_before, pos_after)

	print("    [M2] idle_thrum=%s(amp=%.2f) hover_bright=%s(x%.2f,peers=%d) uncomm_thrum=%s(%s,amp=%.2f) post_commit_thrum=%s broken_bright=%s broken_thrum=%s(%s) node_drift=%.6f" % [
		idle_fb["thrum_active"], float(idle_fb["thrum_amplitude"]),
		hover_fb["brightened"], float(hover_fb["brightness_multiplier"]), (hover_fb["brightened_peer_ids"] as Array).size(),
		uncomm_fb["thrum_active"], uncomm_fb["thrum_reason"], float(uncomm_fb["thrum_amplitude"]),
		post_commit_fb["thrum_active"],
		broken_fb["brightened"], broken_fb["thrum_active"], broken_fb["thrum_reason"],
		drift
	])
	sb.queue_free()
	return (
		not bool(idle_fb["thrum_active"]) and float(idle_fb["thrum_amplitude"]) == 0.0 and not bool(idle_fb["ambient_thrum"])
		and bool(hover_fb["brightened"]) and float(hover_fb["brightness_multiplier"]) > 1.3 and (hover_fb["brightened_peer_ids"] as Array).size() >= 2
		and not bool(hover_fb["thrum_active"])
		and bool(uncomm_fb["thrum_active"]) and str(uncomm_fb["thrum_reason"]) == "uncommitted_edit"
		and not bool(post_commit_fb["thrum_active"])
		and not bool(broken_fb["brightened"]) and bool(broken_fb["thrum_active"]) and str(broken_fb["thrum_reason"]) == "broken_provenance"
		and drift < 0.00001
	)


func _test_3_epistemic_checkpointing() -> bool:
	var sb: Node = await _spawn_sandbox()
	var pos_before: Dictionary = _snapshot_admissible_positions(sb)
	sb.call("apply_projection_preset", AxisProjectionScript.PRESET_SIGNAL_SCALE, true)
	sb.call("select_closure", "clo_fr_utopia_as_procedure")
	var payload: Dictionary = WeightVectorEngineScript.build_override_payload(0.96, {}, WeightVectorEngineScript.MODE_HUMAN_OVERRIDE)
	await sb.call("_commit_ascription", "clo_fr_utopia_as_procedure", WeightVectorEngineScript.KIND_WEIGHT_OVERRIDE, payload, "Epistemic anchor")
	var cps: Dictionary = sb.call("get_epistemic_checkpoints")
	var counts: Dictionary = cps["counts"]
	sb.call("apply_projection_preset", AxisProjectionScript.PRESET_MULTIPLANE, true)
	var pos_after: Dictionary = _snapshot_admissible_positions(sb)
	var drift: float = _max_pos_drift(pos_before, pos_after)

	print("    [M3] total=%d explored=%d attributed=%d committed=%d coercive_nudges=%d prompts=%d node_drift=%.6f" % [
		int(cps["total"]),
		int(counts[GameNavPrototypeScript.CP_EXPLORED_REGION]),
		int(counts[GameNavPrototypeScript.CP_ATTRIBUTED_CLOSURE]),
		int(counts[GameNavPrototypeScript.CP_COMMITTED_EDIT]),
		int(cps["coercive_nudges"]),
		(cps["pressure_prompts"] as Array).size(),
		drift
	])
	sb.queue_free()
	return (
		int(counts[GameNavPrototypeScript.CP_EXPLORED_REGION]) >= 1
		and int(counts[GameNavPrototypeScript.CP_ATTRIBUTED_CLOSURE]) >= 1
		and int(counts[GameNavPrototypeScript.CP_COMMITTED_EDIT]) >= 1
		and int(cps["coercive_nudges"]) == 0
		and (cps["pressure_prompts"] as Array).is_empty()
		and drift < 0.00001
	)


func _test_4_two_closure_comparison_pin() -> bool:
	var sb: Node = await _spawn_sandbox()
	var pos_before: Dictionary = _snapshot_admissible_positions(sb)
	var payload: Dictionary = WeightVectorEngineScript.build_override_payload(0.96, {}, WeightVectorEngineScript.MODE_HUMAN_OVERRIDE)
	await sb.call("_commit_ascription", "clo_fr_utopia_as_procedure", WeightVectorEngineScript.KIND_WEIGHT_OVERRIDE, payload, "Pin test")

	sb.call("pin_closure_for_comparison", "clo_fr_utopia_as_procedure")
	var one_pin: Dictionary = sb.call("get_comparison_state")
	var two_pin: Dictionary = sb.call("pin_closure_for_comparison", "clo_fr_remembering_forward")
	var left: Dictionary = two_pin["left"]
	var right: Dictionary = two_pin["right"]
	var deltas: Dictionary = two_pin["deltas"]
	var prov_cmp: Dictionary = two_pin["provenance_comparison"]

	var three_pin: Dictionary = sb.call("pin_closure_for_comparison", "clo_fr_notation_as_score")
	var pos_after: Dictionary = _snapshot_admissible_positions(sb)
	var drift: float = _max_pos_drift(pos_before, pos_after)

	print("    [M4] ready=%s left_M=%.2f right_M=%.2f delta_M=%.3f shared_src=%d direct_rel=%s cap_after_3rd=%d node_drift=%.6f" % [
		two_pin["ready"],
		float(left["effective_m"]), float(right["effective_m"]), float(deltas["delta_m"]),
		(prov_cmp["shared_sources"] as Array).size(),
		prov_cmp["direct_relation"],
		(three_pin["pinned_ids"] as Array).size(),
		drift
	])
	sb.queue_free()
	return (
		not bool(one_pin["ready"])
		and bool(two_pin["ready"])
		and absf(float(left["effective_m"]) - 0.96) < 0.001
		and (prov_cmp["shared_sources"] as Array).has("src_fr_portfolio_may2026")
		and bool(prov_cmp["direct_relation"])
		and (three_pin["pinned_ids"] as Array).size() == 2
		and drift < 0.00001
	)


func _test_5_rewindable_breadcrumbs() -> bool:
	var sb: Node = await _spawn_sandbox()
	var proto: RefCounted = sb.call("get_game_nav_prototype")

	var orig_w: Dictionary = sb.call("get_weight", "clo_fr_utopia_as_procedure")
	var orig_m: float = float((orig_w["effective"] as Dictionary)["magnitude"])
	var orig_pose: Dictionary = sb.call("get_camera_pose")
	var orig_nodes: Dictionary = _snapshot_admissible_positions(sb)
	var bc_nav: Dictionary = sb.call("record_navigation_breadcrumb", "initial_TY")
	var idx_nav: int = int(bc_nav["index"])

	sb.call("apply_projection_preset", AxisProjectionScript.PRESET_SIGNAL_SCALE, true)
	sb.set("_orbit_yaw", 1.15)
	sb.call("_apply_camera")
	var payload: Dictionary = WeightVectorEngineScript.build_override_payload(0.96, {}, WeightVectorEngineScript.MODE_HUMAN_OVERRIDE)
	await sb.call("_commit_ascription", "clo_fr_utopia_as_procedure", WeightVectorEngineScript.KIND_WEIGHT_OVERRIDE, payload, "Rewind test")
	var edited_w: Dictionary = sb.call("get_weight", "clo_fr_utopia_as_procedure")
	var edited_m: float = float((edited_w["effective"] as Dictionary)["magnitude"])

	var bcs: Array = proto.get_breadcrumbs()
	var pre_edit_idx: int = -1
	for bc_any in bcs:
		if str(bc_any.get("kind", "")) == "pre_edit":
			pre_edit_idx = int(bc_any["index"])
	var rew_edit: Dictionary = sb.call("rewind_to_breadcrumb", pre_edit_idx)
	var restored_w: Dictionary = sb.call("get_weight", "clo_fr_utopia_as_procedure")
	var restored_m: float = float((restored_w["effective"] as Dictionary)["magnitude"])

	var rew_nav: Dictionary = sb.call("rewind_to_breadcrumb", idx_nav)
	var restored_proj: Dictionary = sb.call("get_projection")
	var restored_pose: Dictionary = sb.call("get_camera_pose")
	var restored_nodes: Dictionary = _snapshot_admissible_positions(sb)
	var p_restored: Vector3 = restored_pose["position"]
	var p_orig: Vector3 = orig_pose["position"]
	var pose_drift: float = p_restored.distance_to(p_orig)
	var node_drift: float = _max_pos_drift(orig_nodes, restored_nodes)

	print("    [M5] orig_M=%.3f edited_M=%.3f rewound_M=%.3f proj=%s×%s pose_drift=%.6f node_drift=%.6f" % [
		orig_m, edited_m, restored_m, restored_proj["h_axis"], restored_proj["v_axis"], pose_drift, node_drift
	])
	sb.queue_free()
	return (
		bool(rew_edit["ok"]) and bool(rew_nav["ok"])
		and absf(edited_m - 0.96) < 0.001
		and absf(restored_m - orig_m) < 0.0001
		and restored_proj["h_axis"] == "T" and restored_proj["v_axis"] == "Y"
		and pose_drift < 0.00001 and node_drift < 0.00001
	)


func _test_6_cross_session_memory() -> bool:
	var sb1: Node = await _spawn_sandbox()
	var p1: Dictionary = WeightVectorEngineScript.build_override_payload(0.96, {}, WeightVectorEngineScript.MODE_HUMAN_OVERRIDE)
	await sb1.call("_commit_ascription", "clo_fr_utopia_as_procedure", WeightVectorEngineScript.KIND_WEIGHT_OVERRIDE, p1, "Session 1 anchor")
	sb1.call("apply_projection_preset", AxisProjectionScript.PRESET_SIGNAL_SCALE, true)
	sb1.call("pin_closure_for_comparison", "clo_fr_utopia_as_procedure")
	sb1.call("pin_closure_for_comparison", "clo_fr_remembering_forward")
	var saved: Dictionary = sb1.call("save_session_memory", TEMP_MEMORY_PATH)
	sb1.queue_free()
	await process_frame

	var sb2: Node = await _spawn_sandbox()
	var loaded: Dictionary = sb2.call("load_session_memory", TEMP_MEMORY_PATH)
	var proto2: RefCounted = sb2.call("get_game_nav_prototype")
	var proj2: Dictionary = sb2.call("get_projection")
	var pins2: Array = proto2.get_pinned_ids()
	var origin_past_before: String = proto2.get_attribution_origin("clo_fr_utopia_as_procedure")
	var p2: Dictionary = WeightVectorEngineScript.build_override_payload(0.88, {}, WeightVectorEngineScript.MODE_HUMAN_OVERRIDE)
	await sb2.call("_commit_ascription", "clo_fr_remembering_forward", WeightVectorEngineScript.KIND_WEIGHT_OVERRIDE, p2, "Session 2 edit")
	var origin_past_after: String = proto2.get_attribution_origin("clo_fr_utopia_as_procedure")
	var origin_curr: String = proto2.get_attribution_origin("clo_fr_remembering_forward")
	var s2_nodes: Dictionary = _snapshot_admissible_positions(sb2)
	sb2.call("apply_projection_preset", AxisProjectionScript.PRESET_SIGNAL_SCALE, true)
	var s2_analytical: Dictionary = _snapshot_admissible_positions(sb2)
	var drift: float = _max_pos_drift(s2_nodes, s2_analytical)

	print("    [M6] saved=%s loaded=%s proj=%s×%s pins=%d past_origin=%s curr_origin=%s node_drift=%.6f" % [
		saved["ok"], loaded["ok"], proj2["h_axis"], proj2["v_axis"], pins2.size(),
		origin_past_after, origin_curr, drift
	])
	sb2.queue_free()
	return (
		bool(saved["ok"]) and bool(loaded["ok"])
		and proj2["h_axis"] == "W" and proj2["v_axis"] == "Z"
		and pins2.size() == 2
		and origin_past_before == "past_session"
		and origin_past_after == "past_session"
		and origin_curr == "current_session"
		and drift < 0.00001
	)
