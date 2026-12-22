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
const DualGridControllerScript = preload(
	"res://addons/synaxes/scripts/pattern_space/dual_grid_controller.gd"
)
const WorkspaceBootstrapperScript = preload("res://scripts/workspace_bootstrapper.gd")
const SynAxesThemeScript = preload("res://scripts/synaxes_theme.gd")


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
	failures += _expect(_test_dimmed_label_keeps_true_magnitude(), "dimmed Label3D keeps true M")
	failures += _expect(_test_quarantine_uses_readable_name(), "quarantine label uses short_display_name")
	failures += _expect(_test_canvas_title_truncation(), "canvas titles truncate cleanly")
	failures += _expect(_test_quarantine_rim_outside_cluster(), "quarantine rim outside cluster")
	failures += _expect(await _test_manual_quarantine_offline(), "manual quarantine offline")
	failures += _expect(_test_preserve_active_hub_workspace(), "cold bootstrap preserves active Hub workspace")
	failures += _expect(await _test_rationale_clears_on_selection_change(), "RationaleEdit clears on selection change")
	if failures == 0:
		print("PASS: test_sandbox_e2e_regressions (%d checks)" % 13)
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
	SandboxVisualsScript.sync_reference_axis_labels(world, poles, false)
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
		and top.position.y <= 4.8
	)
	SandboxVisualsScript.sync_reference_axis_labels(world, poles, true)
	ok = ok and right.position.x < 4.0
	world.queue_free()
	return ok


func _test_audit_toggles_stay_synced() -> bool:
	## Top-bar Audit is the single source of truth (Inspector duplicate removed).
	var packed: PackedScene = load("res://addons/synaxes/scenes/weight_axis_sandbox.tscn") as PackedScene
	if packed == null:
		return false
	var sandbox: Node = packed.instantiate()
	root.add_child(sandbox)
	await process_frame
	await process_frame
	var hud: Node = sandbox.get("_hud")
	if hud == null or not hud.has_method("set_audit_pressed"):
		sandbox.queue_free()
		return false
	sandbox.call("_set_audit_lens", true)
	var ok: bool = bool(sandbox.get("_show_gated"))
	var top: PanelContainer = sandbox.find_child("TopPill", true, false) as PanelContainer
	var found_audit := false
	if top != null:
		for child in top.find_children("*", "Button", true, false):
			if child is Button and str(child.text).begins_with("Audit"):
				found_audit = true
				ok = ok and bool((child as Button).button_pressed)
				break
	ok = ok and found_audit
	sandbox.call("_set_audit_lens", false)
	ok = ok and (not bool(sandbox.get("_show_gated")))
	# Inspector must not reintroduce a duplicate Audit control.
	ok = ok and (
		sandbox.find_child("AuditLensToggle", true, false) == null
		and sandbox.find_child("NavPill", true, false) == null
	)
	sandbox.queue_free()
	return ok


func _weight_fixture(magnitude: float) -> Dictionary:
	return {
		"visual_state": WeightVectorEngineScript.VISUAL_PROVISIONAL,
		"provisional": {
			"magnitude": magnitude,
			"dominant_factor": WeightVectorEngineScript.FACTOR_PROVENANCE,
			"components": {},
			"pole": "between",
		},
		"effective": {"magnitude": magnitude, "override_delta": 0.0, "has_human_override": false},
		"can_override": true,
		"excluded_sources": [],
		"closure_id": "clo_e2e_dim_probe",
	}


func _test_dimmed_label_keeps_true_magnitude() -> bool:
	var true_m: float = 0.851
	var node: Node3D = SandboxVisualsScript.make_closure_node(
		"clo_e2e_dim_probe",
		_weight_fixture(true_m),
		Vector3.ZERO,
		true,
		0,
		"Dim Probe"
	)
	var label: Label3D = node.get_node_or_null("Label") as Label3D
	var ok: bool = label != null and label.text.find("M 0.85") >= 0 and label.text.find("M 0.38") < 0
	node.free()
	return ok


func _test_canvas_title_truncation() -> bool:
	var long_title: String = "Latent space as field of unrealised programs and more"
	var short_title: String = SandboxVisualsScript.truncate_canvas_title(long_title, 34)
	if short_title.length() > 34 or short_title.find("…") < 0:
		return false
	var node: Node3D = SandboxVisualsScript.make_closure_node(
		"clo_long",
		_weight_fixture(0.77),
		Vector3.ZERO,
		false,
		0,
		long_title
	)
	var label: Label3D = node.get_node_or_null("Label") as Label3D
	var ok: bool = label != null and label.text.find("…") >= 0 and label.text.find("M 0.77") >= 0
	node.free()
	return ok


func _test_quarantine_rim_outside_cluster() -> bool:
	var rim: Vector3 = DualGridControllerScript.quarantine_rim_position(0, 2)
	return rim.x > AxisProjectionScript.SPAN_H + 1.2 and absf(rim.z) < 1.0


func _test_manual_quarantine_offline() -> bool:
	var packed: PackedScene = load("res://addons/synaxes/scenes/weight_axis_sandbox.tscn") as PackedScene
	if packed == null:
		return false
	var sandbox: Node = packed.instantiate()
	root.add_child(sandbox)
	await process_frame
	await process_frame
	var signals := {
		"schema": "stfx.closure_signals.v1",
		"closure_id": "clo_park_me",
		"content_hash": "hash_park",
		"provenance_signals": {
			"chain_complete": true,
			"human_committed": true,
			"verified_source_hash_count": 1,
			"resolved_source_ids": ["src_a"],
			"missing_source_ids": [],
		},
		"admissibility_signals": {"verdict": "admissible", "excluded_sources": []},
		"relational_signals": {"connected_closure_ids": ["clo_b"]},
	}
	await sandbox.apply_signal_fixtures([signals], {}, true, {})
	sandbox.select_closure("clo_park_me")
	await process_frame
	var q_btn: Button = sandbox.get("_quarantine_button") as Button
	var readout: Label = sandbox.get("_magnitude_readout") as Label
	var ok: bool = q_btn != null and not q_btn.disabled and readout != null and readout.text.find("M ") >= 0
	sandbox.set("hub", null)
	if sandbox.get("_rationale_edit"):
		sandbox.get("_rationale_edit").text = "Park for review."
	await sandbox._on_quarantine_pressed()
	await process_frame
	var weight: Dictionary = sandbox.get_weight("clo_park_me")
	ok = ok and str(weight.get("visual_state", "")) == WeightVectorEngineScript.VISUAL_HARD_EXCLUDED
	ok = ok and bool(weight.get("can_release_quarantine", false))
	ok = ok and (not bool(weight.get("can_override", true)))
	sandbox.queue_free()
	return ok


func _test_quarantine_uses_readable_name() -> bool:
	var node: Node3D = SandboxVisualsScript.make_quarantine_node(
		"clo_e2e_gated_noise",
		Vector3.ZERO,
		"Gated Noise"
	)
	var label: Label3D = null
	for child in node.get_children():
		if child is Label3D:
			label = child
			break
	var ok: bool = (
		label != null
		and label.text.find("Gated Noise") >= 0
		and label.text.find("clo_e2e_gated_noise") < 0
	)
	node.free()
	return ok


func _test_preserve_active_hub_workspace() -> bool:
	var preserved: Dictionary = WorkspaceBootstrapperScript.parse_active_workspace({
		"ok": true,
		"data": {
			"workspace": {
				"name": "E2E Hub Store",
				"slug": "e2e-hub-store",
				"root": "/tmp/synesyn-hub/e2e-hub-store",
			}
		},
	})
	if preserved.is_empty():
		return false
	if str(preserved.get("name", "")) != "E2E Hub Store":
		return false
	if str(preserved.get("slug", "")) != "e2e-hub-store":
		return false
	if str(preserved.get("root_base", "")) != "/tmp/synesyn-hub":
		return false
	var empty_hub: Dictionary = WorkspaceBootstrapperScript.parse_active_workspace({
		"ok": true,
		"data": {"workspace": {"name": null, "slug": null, "root": null}},
	})
	return empty_hub.is_empty()


func _test_rationale_clears_on_selection_change() -> bool:
	var packed: PackedScene = load("res://addons/synaxes/scenes/weight_axis_sandbox.tscn") as PackedScene
	if packed == null:
		return false
	var sandbox: Node = packed.instantiate()
	root.add_child(sandbox)
	await process_frame
	await process_frame
	var rationale: TextEdit = sandbox.get_node_or_null(
		"SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/RationaleEdit"
	) as TextEdit
	if rationale == null:
		sandbox.queue_free()
		return false
	# Light Nordic paper style must be applied (not dark default fill).
	var style_any: Variant = rationale.get_theme_stylebox("normal")
	if typeof(style_any) != TYPE_OBJECT:
		sandbox.queue_free()
		return false
	var style: StyleBoxFlat = style_any as StyleBoxFlat
	if style == null or style.bg_color.v < 0.85:
		sandbox.queue_free()
		return false
	var w_a: Dictionary = _weight_fixture(0.9)
	w_a["closure_id"] = "clo_a"
	var w_b: Dictionary = _weight_fixture(0.2)
	w_b["closure_id"] = "clo_b"
	w_b["can_override"] = false
	sandbox.call("_update_inspector", w_a)
	rationale.text = "Forward Remembrance rationale"
	sandbox.set("_rationale_for_closure_id", "clo_a")
	sandbox.call("_update_inspector", w_b)
	var ok: bool = rationale.text.strip_edges().is_empty()
	sandbox.queue_free()
	return ok
