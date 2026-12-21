extends SceneTree
## Phase-2 sensemaking affordances: chunk drawer, edges, passage, filter/hub popover.

const WeightVectorEngineScript = preload(
	"res://addons/synaxes/scripts/pattern_space/weight_vector_engine.gd"
)
const SandboxChunkDrawerScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_chunk_drawer.gd"
)
const SandboxEdgeThreadsScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_edge_threads.gd"
)
const SandboxPassagePanelScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_passage_panel.gd"
)
const SandboxCorpusFilterScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_corpus_filter.gd"
)
const SandboxHubPopoverScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_hub_popover.gd"
)
const SandboxHudControllerScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_hud_controller.gd"
)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: int = 0
	failures += _expect(_test_chunk_member_rows_and_unfold(), "chunk member rows + unfold target")
	failures += _expect(_test_relation_jump_rows_and_threads(), "relation jump rows + curved threads")
	failures += _expect(_test_passage_provenance_helpers(), "passage + provenance helpers")
	failures += _expect(_test_corpus_filter_modes(), "corpus filter All/Overridden/Excluded")
	failures += _expect(_test_hub_popover_helpers(), "hub popover URL + workspace summary")
	failures += _expect(await _test_hud_filter_and_hub_popover(), "HUD filter strip + hub popover")
	failures += _expect(await _test_sandbox_chunk_select_opens_drawer(), "sandbox chunk select opens drawer")
	if failures == 0:
		print("PASS: test_sandbox_sensemaking (%d checks)" % 7)
		quit(0)
	else:
		printerr("FAIL: test_sandbox_sensemaking (%d failures)" % failures)
		quit(1)


func _expect(ok: bool, label: String) -> int:
	if ok:
		print("  ok — ", label)
		return 0
	printerr("  FAIL — ", label)
	return 1


func _weight(cid: String, magnitude: float, visual: String = WeightVectorEngineScript.VISUAL_PROVISIONAL, overridden: bool = false) -> Dictionary:
	return {
		"closure_id": cid,
		"visual_state": visual,
		"provisional": {"magnitude": magnitude, "dominant_factor": WeightVectorEngineScript.FACTOR_PROVENANCE, "components": {}, "pole": "between"},
		"effective": {
			"magnitude": magnitude,
			"override_delta": 0.1 if overridden else 0.0,
			"has_human_override": overridden,
		},
		"can_override": visual != WeightVectorEngineScript.VISUAL_HARD_EXCLUDED,
		"excluded_sources": [],
	}


func _test_chunk_member_rows_and_unfold() -> bool:
	var entity := {
		"is_singular": false,
		"member_ids": ["clo_b", "clo_a"],
		"count": 2,
		"effective_magnitude": 0.93,
		"badge": "2 · max M=0.93",
		"prefix_row": [1],
		"prefix_col": [2],
	}
	var weights := {
		"clo_a": _weight("clo_a", 0.80),
		"clo_b": _weight("clo_b", 0.93),
	}
	var meta := {
		"clo_a": {"title": "Alpha"},
		"clo_b": {"title": "Beta"},
	}
	var rows: Array = SandboxChunkDrawerScript.member_rows(entity, weights, meta)
	if rows.size() != 2:
		return false
	if str(rows[0].get("closure_id", "")) != "clo_b":
		return false
	if str(SandboxChunkDrawerScript.summary_label(entity)).find("0.93") < 0:
		return false
	var target: Dictionary = SandboxChunkDrawerScript.unfold_target(entity, 0.55)
	return float(target.get("target_z", 1.0)) < 0.55 and typeof(target.get("prefix_row", null)) == TYPE_ARRAY


func _test_relation_jump_rows_and_threads() -> bool:
	var rel := {
		"outbound": [{"from": "clo_a", "to": "clo_b", "type": "extends", "direction": "outbound"}],
		"inbound": [{"from": "clo_c", "to": "clo_a", "type": "grounds", "direction": "inbound"}],
	}
	var rows: Array = SandboxEdgeThreadsScript.neighbor_jump_rows(rel)
	if rows.size() != 2:
		return false
	var has_out := false
	var has_in := false
	for row_any in rows:
		var label_text: String = str(row_any.get("label", ""))
		if label_text.find("→ extends") >= 0:
			has_out = true
		if label_text.find("← grounds") >= 0:
			has_in = true
	if not (has_out and has_in):
		return false
	var parts: Array = SandboxEdgeThreadsScript.make_curved_thread(Vector3.ZERO, Vector3(2, 0, 1), false)
	return parts.size() >= 3


func _test_passage_provenance_helpers() -> bool:
	var listed := {
		"title": "Demo Closure",
		"rationale": "A short passage body for calibration.",
		"provenance": {"produced_by": "partner.catalog@v1"},
		"selected": {"chunk_ids": ["chk_1"]},
	}
	var signals := {
		"provenance_signals": {
			"produced_by": "partner.catalog@v1",
			"created_at": "2024-01-01T00:00:00Z",
			"chain_complete": true,
			"human_committed": true,
			"resolved_source_ids": ["src_a"],
		}
	}
	var excerpt: String = SandboxPassagePanelScript.passage_excerpt_from_listed(listed, {})
	if excerpt.find("short passage") < 0:
		return false
	var prov: PackedStringArray = SandboxPassagePanelScript.provenance_lines(signals, listed)
	if prov.is_empty() or str(prov[0]).find("partner.catalog@v1") < 0:
		return false
	var hist: PackedStringArray = SandboxPassagePanelScript.ascription_history_lines([{
		"kind": "weight_override",
		"rationale": "calibrate",
		"by": {"id": "u1", "label": "Tester"},
		"payload": {"effective_magnitude": 0.99},
	}])
	return hist.size() == 1 and str(hist[0]).find("0.99") >= 0


func _test_corpus_filter_modes() -> bool:
	var w_over := _weight("clo_o", 0.9, WeightVectorEngineScript.VISUAL_HUMAN_ASCRIBED, true)
	var w_ex := _weight("clo_x", 0.0, WeightVectorEngineScript.VISUAL_HARD_EXCLUDED)
	var w_norm := _weight("clo_n", 0.5)
	if not SandboxCorpusFilterScript.matches_closure("clo_o", w_over, {"title": "Override Me"}, {"mode": "overridden", "query": ""}):
		return false
	if SandboxCorpusFilterScript.matches_closure("clo_n", w_norm, {"title": "Normal"}, {"mode": "overridden", "query": ""}):
		return false
	if not SandboxCorpusFilterScript.matches_closure("clo_x", w_ex, {"title": "Noise"}, {"mode": "excluded", "query": ""}):
		return false
	if not SandboxCorpusFilterScript.matches_closure("clo_n", w_norm, {"title": "Flusser Apparatus"}, {"mode": "all", "query": "flusser"}):
		return false
	if SandboxCorpusFilterScript.matches_closure("clo_n", w_norm, {"title": "Other"}, {"mode": "all", "query": "flusser"}):
		return false
	if SandboxCorpusFilterScript.is_active({"query": "", "mode": "all"}):
		return false
	if not SandboxCorpusFilterScript.is_active({"query": "x", "mode": "all"}):
		return false
	return true


func _test_hub_popover_helpers() -> bool:
	var url: String = SandboxHubPopoverScript.normalize_base_url("127.0.0.1:8765")
	if url != "http://127.0.0.1:8765":
		return false
	var summary: Dictionary = SandboxHubPopoverScript.workspace_summary({
		"ok": true,
		"data": {"workspace": {"name": "E2E", "slug": "e2e", "root": "/tmp/e2e"}},
	})
	return str(summary.get("label", "")).find("E2E") >= 0


func _test_hud_filter_and_hub_popover() -> bool:
	var host := Control.new()
	host.size = Vector2(1440, 900)
	root.add_child(host)
	var hud: Node = SandboxHudControllerScript.new()
	host.add_child(hud)
	hud.configure(host, null, null)
	hud.build_chrome()
	var filter_pop: PanelContainer = host.find_child("CorpusFilterPopover", true, false) as PanelContainer
	var hub_pop: PanelContainer = host.find_child("HubConnectionPopover", true, false) as PanelContainer
	var filter_btn: Button = host.find_child("FilterToggle", true, false) as Button
	if filter_pop == null or hub_pop == null or filter_btn == null:
		host.queue_free()
		return false
	if host.find_child("CorpusFilterPill", true, false) != null:
		host.queue_free()
		return false
	hud.set_corpus_filter({"query": "design", "mode": "overridden"})
	var state: Dictionary = hud.get_corpus_filter()
	var ok: bool = str(state.get("query", "")) == "design" and str(state.get("mode", "")) == "overridden"
	ok = ok and SandboxCorpusFilterScript.is_active(state)
	ok = ok and str(filter_btn.text).find("Filter") >= 0 and str(filter_btn.text).find("·") >= 0
	hud.call("_toggle_filter_popover")
	ok = ok and filter_pop.visible
	hud.call("_toggle_hub_popover")
	ok = ok and hub_pop.visible and not filter_pop.visible
	host.queue_free()
	return ok


func _test_sandbox_chunk_select_opens_drawer() -> bool:
	var packed: PackedScene = load("res://addons/synaxes/scenes/weight_axis_sandbox.tscn") as PackedScene
	if packed == null:
		return false
	var sandbox: Node = packed.instantiate()
	root.add_child(sandbox)
	await process_frame
	await process_frame
	var sense: Node = sandbox.get("_sense")
	if sense == null:
		sandbox.queue_free()
		return false
	var entity := {
		"is_singular": false,
		"member_ids": ["clo_a"],
		"count": 1,
		"effective_magnitude": 0.9,
		"badge": "1 · max M=0.90",
		"prefix_row": [],
		"prefix_col": [],
	}
	sandbox.set("_weights_by_id", {"clo_a": _weight("clo_a", 0.9)})
	sandbox.set("_meta_by_id", {"clo_a": {"title": "Alpha"}})
	sense.select_chunk(entity)
	await process_frame
	var ui: Node = sense.get("ui")
	var chunk_section: VBoxContainer = null
	if ui != null:
		chunk_section = ui.get("_chunk_section") as VBoxContainer
	var ok: bool = chunk_section != null and chunk_section.visible
	sandbox.queue_free()
	return ok
