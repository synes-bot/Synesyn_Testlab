extends SceneTree
## Headless invariants for SynAxes WeightVectorEngine (ADR-003).

const WeightVectorEngineScript = preload(
	"res://addons/synaxes/scripts/pattern_space/weight_vector_engine.gd"
)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: int = 0
	failures += _expect(
		_test_admissible_provisional_components(),
		"admissible provisional components / magnitude"
	)
	failures += _expect(
		_test_hard_exclusion_zero_pull_and_no_override(),
		"hard exclusion zeros pull and blocks override"
	)
	failures += _expect(
		_test_human_override_and_release(),
		"human override then release_to_provisional"
	)
	failures += _expect(
		_test_unverified_gate_is_eligible(),
		"unverified gate remains synthesis-eligible"
	)
	failures += _expect(
		_test_human_quarantine_and_release(),
		"human quarantine parks then restores"
	)

	if failures == 0:
		print("PASS: test_weight_vector_engine (%d checks)" % 5)
		quit(0)
	else:
		printerr("FAIL: test_weight_vector_engine (%d failures)" % failures)
		quit(1)


func _expect(ok: bool, label: String) -> int:
	if ok:
		print("  ok — ", label)
		return 0
	printerr("  FAIL — ", label)
	return 1


func _base_signals(verdict: String, relational_closures: Array = []) -> Dictionary:
	return {
		"schema": "stfx.closure_signals.v1",
		"closure_id": "clo_test_weight",
		"content_hash": "sha256:abc",
		"provenance_signals": {
			"chain_complete": true,
			"human_committed": true,
			"verified_source_hash_count": 1,
			"resolved_source_ids": ["src_a"],
			"missing_source_ids": [],
		},
		"admissibility_signals": {
			"verdict": verdict,
			"excluded_sources": [] if verdict == "admissible" else [{
				"source_id": "src_x",
				"rule_id": "ADM_FORBIDDEN_SOURCE_TYPE",
				"rule_category": "forbidden_provenance",
				"matched_value": "promotional",
				"reason": "inadmissible provenance: source_type 'promotional'",
			}],
			"leakage": 0.0,
			"provably_faithful": true,
		},
		"relational_signals": {
			"connected_closure_ids": relational_closures,
			"shared_source_closure_ids": ["clo_other"],
			"connected_chunk_ids": ["chk_1"],
			"connected_memory_ids": [],
		},
		"ascription_summary": {"count": 0},
	}


func _test_admissible_provisional_components() -> bool:
	var weight: Dictionary = WeightVectorEngineScript.compute_from_signals(
		_base_signals("admissible", ["clo_b", "clo_c"])
	)
	var provisional: Dictionary = weight.get("provisional", {})
	var components: Dictionary = provisional.get("components", {})
	if not bool(provisional.get("synthesis_eligible", false)):
		return false
	if float(components.get("provenance", -1.0)) < 0.99:
		# chain+human+full hash → 1.0
		return false
	if absf(float(components.get("admissibility", 0.0)) - 1.0) > 0.001:
		return false
	if float(components.get("relational", 0.0)) <= 0.0:
		return false
	if float(provisional.get("magnitude", 0.0)) <= 0.0:
		return false
	if str(weight.get("visual_state", "")) != WeightVectorEngineScript.VISUAL_PROVISIONAL:
		return false
	if not bool(weight.get("can_override", false)):
		return false
	return true


func _test_hard_exclusion_zero_pull_and_no_override() -> bool:
	var weight: Dictionary = WeightVectorEngineScript.compute_from_signals(
		_base_signals("excluded", ["clo_b"])
	)
	var provisional: Dictionary = weight.get("provisional", {})
	var effective: Dictionary = weight.get("effective", {})
	if bool(provisional.get("synthesis_eligible", true)):
		return false
	if absf(float(provisional.get("magnitude", 1.0))) > 0.0001:
		return false
	if absf(float(effective.get("magnitude", 1.0))) > 0.0001:
		return false
	if str(weight.get("visual_state", "")) != WeightVectorEngineScript.VISUAL_HARD_EXCLUDED:
		return false
	if bool(weight.get("can_override", true)):
		return false
	# Attempted override must not raise effective magnitude.
	var forced: Dictionary = WeightVectorEngineScript.compute_from_signals(
		_base_signals("excluded"),
		{},
		{"effective_magnitude": 0.95, "mode": "human_override", "ascription_id": "asc_x"}
	)
	if absf(float(forced.get("effective", {}).get("magnitude", 1.0))) > 0.0001:
		return false
	if str(forced.get("effective", {}).get("rejected_reason", "")) != "hard_excluded_adr_0016":
		return false
	return true


func _test_human_override_and_release() -> bool:
	var ascriptions: Array = [{
		"kind": "weight_override",
		"ascription_id": "asc_1",
		"by": {"kind": "person", "id": "ayodele", "label": "Ayodele"},
		"payload": {"effective_magnitude": 0.92, "mode": "human_override"},
		"rationale": "Central to synthesis.",
		"created_at": "2026-12-21T12:00:00Z",
	}]
	var active: Dictionary = WeightVectorEngineScript.active_weight_override_from_ascriptions(ascriptions)
	var weight: Dictionary = WeightVectorEngineScript.compute_from_signals(
		_base_signals("admissible"),
		{},
		active
	)
	var effective: Dictionary = weight.get("effective", {})
	if not bool(effective.get("has_human_override", false)):
		return false
	if absf(float(effective.get("magnitude", 0.0)) - 0.92) > 0.0001:
		return false
	if str(weight.get("visual_state", "")) != WeightVectorEngineScript.VISUAL_HUMAN_ASCRIBED:
		return false

	ascriptions.append({
		"kind": "weight_override",
		"ascription_id": "asc_2",
		"by": {"kind": "person", "id": "ayodele"},
		"payload": {"effective_magnitude": 0.0, "mode": "release_to_provisional"},
		"rationale": "Release.",
		"created_at": "2026-12-21T12:05:00Z",
	})
	var released_active: Dictionary = WeightVectorEngineScript.active_weight_override_from_ascriptions(ascriptions)
	if not released_active.is_empty():
		return false
	var released: Dictionary = WeightVectorEngineScript.compute_from_signals(
		_base_signals("admissible"),
		{},
		released_active
	)
	if str(released.get("visual_state", "")) != WeightVectorEngineScript.VISUAL_PROVISIONAL:
		return false
	return true


func _test_unverified_gate_is_eligible() -> bool:
	var weight: Dictionary = WeightVectorEngineScript.compute_from_signals(
		_base_signals("unverified")
	)
	var provisional: Dictionary = weight.get("provisional", {})
	var components: Dictionary = provisional.get("components", {})
	if not bool(provisional.get("synthesis_eligible", false)):
		return false
	if absf(float(components.get("admissibility", 0.0)) - 0.5) > 0.0001:
		return false
	if float(provisional.get("magnitude", 0.0)) <= 0.0:
		return false
	return true


func _test_human_quarantine_and_release() -> bool:
	var ascriptions: Array = [{
		"kind": WeightVectorEngineScript.KIND_QUARANTINE,
		"ascription_id": "asc_q1",
		"by": {"kind": "person", "id": "ayodele", "label": "Ayodele"},
		"payload": {"mode": WeightVectorEngineScript.MODE_HUMAN_QUARANTINE},
		"rationale": "Park for later.",
		"created_at": "2026-12-21T13:00:00Z",
	}]
	if not WeightVectorEngineScript.is_human_quarantined_from_ascriptions(ascriptions):
		return false
	var parked: Dictionary = WeightVectorEngineScript.compute_from_signals(
		_base_signals("admissible"),
		{},
		{},
		true
	)
	if str(parked.get("visual_state", "")) != WeightVectorEngineScript.VISUAL_HARD_EXCLUDED:
		return false
	if bool(parked.get("can_override", true)):
		return false
	if not bool(parked.get("can_release_quarantine", false)):
		return false
	if str(parked.get("effective", {}).get("rejected_reason", "")) != "human_quarantine":
		return false
	# Policy-excluded cannot be restored via quarantine release flags.
	var policy_ex: Dictionary = WeightVectorEngineScript.compute_from_signals(
		_base_signals("excluded"),
		{},
		{},
		false
	)
	if bool(policy_ex.get("can_release_quarantine", true)):
		return false
	ascriptions.append({
		"kind": WeightVectorEngineScript.KIND_QUARANTINE,
		"ascription_id": "asc_q2",
		"by": {"kind": "person", "id": "ayodele"},
		"payload": {"mode": WeightVectorEngineScript.MODE_RELEASE_QUARANTINE},
		"rationale": "Restore.",
		"created_at": "2026-12-21T13:05:00Z",
	})
	if WeightVectorEngineScript.is_human_quarantined_from_ascriptions(ascriptions):
		return false
	return true
