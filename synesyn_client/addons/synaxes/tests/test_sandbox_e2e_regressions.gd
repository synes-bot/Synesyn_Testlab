extends SceneTree
## Regression coverage for live Hub E2E bugs (override merge, meta enrich, floor poles).

const WeightVectorEngineScript = preload(
	"res://addons/synaxes/scripts/pattern_space/weight_vector_engine.gd"
)
const SandboxHubBridgeScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_hub_bridge.gd"
)
const SandboxVisualsScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_visuals.gd"
)
const AxisProjectionScript = preload(
	"res://addons/synaxes/scripts/pattern_space/axis_projection.gd"
)
func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: int = 0
	failures += _expect(_test_meta_enriches_nested_created_at(), "meta reads provenance_signals.created_at")
	failures += _expect(_test_short_display_name(), "readable display names strip clo_e2e_")
	failures += _expect(_test_hub_bridge_defaults(), "hub bridge default URL + synthetic meta")
	failures += _expect(await _test_apply_fixtures_merge_keeps_siblings(), "override merge keeps sibling closures")
	failures += _expect(_test_floor_poles_follow_projection(), "3D floor poles follow W×Z")
	failures += _expect(await _test_audit_toggles_stay_synced(), "audit lens toggles stay synced")
	if failures == 0:
		print("PASS: test_sandbox_e2e_regressions (%d checks)" % 6)
		quit(0)
	else:
		printerr("FAIL: test_sandbox_e2e_regressions (%d failures)" % failures)
		quit(1)


func _expect(ok: bool, label: String) -> int:
	if ok:
		print("  ok — ", label)
		return 0
	printerr("  FAIL — ", label)
	return 1


func _signals_fixture(cid: String, created_at: String = "") -> Dictionary:
	return {
		"schema": "stfx.closure_signals.v1",
		"closure_id": cid,
		"content_hash": "sha256:%s" % cid,
		"provenance_signals": {
			"chain_complete": true,
			"human_committed": true,
			"created_at": created_at,
			"verified_source_hash_count": 1,
			"resolved_source_ids": ["src_a"],
			"missing_source_ids": [],
		},
		"admissibility_signals": {
			"verdict": "admissible",
			"excluded_sources": [],
			"leakage": 0.0,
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
	}


func _test_meta_enriches_nested_created_at() -> bool:
	var meta: Dictionary = SandboxHubBridgeScript.enrich_meta_from_signals(
		_signals_fixture("clo_e2e_alpha", "2024-06-15T12:00:00Z"),
		{"title": "Alpha Design"}
	)
	if str(meta.get("created_at", "")) != "2024-06-15T12:00:00Z":
		return false
	if str(meta.get("title", "")) != "Alpha Design":
		return false
	if str(meta.get("orientation", {}).get("quadrant", "")).is_empty():
		return false
	return true


func _test_short_display_name() -> bool:
	var short_name: String = SandboxHubBridgeScript.short_display_name(
		"clo_e2e_flusser_apparatus",
		{}
	)
	if short_name != "flusser_apparatus":
		return false
	var titled: String = SandboxHubBridgeScript.short_display_name(
		"clo_e2e_x",
		{"title": "Flusser Apparatus"}
	)
	return titled == "Flusser Apparatus"


func _test_hub_bridge_defaults() -> bool:
	if SandboxHubBridgeScript.DEFAULT_HUB_HINT.find("127.0.0.1") < 0:
		return false
	var bare: Dictionary = SandboxHubBridgeScript.enrich_meta_from_signals(
		_signals_fixture("clo_e2e_spread_probe", ""),
		{}
	)
	if str(bare.get("created_at", "")).is_empty():
		return false
	if str(bare.get("orientation", {}).get("quadrant", "")).is_empty():
		return false
	return true


func _test_apply_fixtures_merge_keeps_siblings() -> bool:
	var packed: PackedScene = load("res://addons/synaxes/scenes/weight_axis_sandbox.tscn") as PackedScene
	if packed == null:
		return false
	var sandbox: Node = packed.instantiate()
	root.add_child(sandbox)
	await process_frame
	var a: Dictionary = _signals_fixture("clo_a", "2024-01-01T00:00:00Z")
	var b: Dictionary = _signals_fixture("clo_b", "2024-02-01T00:00:00Z")
	var first: Dictionary = await sandbox.call("apply_signal_fixtures", [a, b], {}, true)
	if int(first.get("count", 0)) != 2:
		sandbox.queue_free()
		return false
	var ascriptions := {
		"clo_a": [{
			"kind": "weight_override",
			"ascription_id": "asc_1",
			"payload": {"effective_magnitude": 0.99, "mode": "human_override"},
			"by": {"kind": "person", "id": "tester"},
			"rationale": "test",
		}],
	}
	var second: Dictionary = await sandbox.call(
		"apply_signal_fixtures",
		[_signals_fixture("clo_a", "2024-01-01T00:00:00Z")],
		ascriptions,
		false
	)
	var weight_b: Dictionary = sandbox.call("get_weight", "clo_b")
	var weight_a: Dictionary = sandbox.call("get_weight", "clo_a")
	var ok: bool = int(second.get("count", 0)) == 2 and weight_b.size() > 0
	if str(weight_a.get("visual_state", "")) != WeightVectorEngineScript.VISUAL_HUMAN_ASCRIBED:
		ok = false
	sandbox.queue_free()
	return ok


func _test_floor_poles_follow_projection() -> bool:
	var world := Node3D.new()
	root.add_child(world)
	SandboxVisualsScript.ensure_reference_axes(world)
	var poles: Dictionary = AxisProjectionScript.pole_labels(
		AxisProjectionScript.AXIS_W,
		AxisProjectionScript.AXIS_Z
	)
	SandboxVisualsScript.sync_reference_axis_labels(world, poles)
	var axes: Node3D = world.get_node("ReferenceAxes") as Node3D
	var left: Label3D = axes.get_node("PoleHLeft") as Label3D
	var right: Label3D = axes.get_node("PoleHRight") as Label3D
	var top: Label3D = axes.get_node("PoleVTop") as Label3D
	var bottom: Label3D = axes.get_node("PoleVBottom") as Label3D
	var ok: bool = (
		left.text == "Minimum"
		and right.text == "Maximum"
		and top.text == "Manifold"
		and bottom.text == "Singular"
	)
	world.queue_free()
	return ok


func _test_audit_toggles_stay_synced() -> bool:
	var packed: PackedScene = load("res://addons/synaxes/scenes/weight_axis_sandbox.tscn") as PackedScene
	if packed == null:
		return false
	var sandbox: Node = packed.instantiate()
	root.add_child(sandbox)
	await process_frame
	await process_frame
	sandbox.call("_set_audit_lens", true)
	var audit_toggle: CheckButton = sandbox.get_node_or_null(
		"SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/AuditLensToggle"
	) as CheckButton
	var hud: Node = sandbox.get("_hud")
	var ok: bool = audit_toggle != null and audit_toggle.button_pressed
	if hud != null and hud.has_method("set_audit_pressed"):
		# Inspector → HUD already synced via _set_audit_lens; flip via HUD signal path.
		sandbox.call("_set_audit_lens", false)
		ok = ok and (not audit_toggle.button_pressed)
		sandbox.call("_set_audit_lens", true)
		ok = ok and audit_toggle.button_pressed
	else:
		ok = false
	sandbox.queue_free()
	return ok
