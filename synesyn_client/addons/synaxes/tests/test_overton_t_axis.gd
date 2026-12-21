extends SceneTree
## Headless invariants for Window of Overton + T-axis (Phase 3 / ADR-0037).

const NavStanceScript = preload(
	"res://addons/synaxes/scripts/pattern_space/nav_stance.gd"
)
const WindowOfOvertonScript = preload(
	"res://addons/synaxes/scripts/pattern_space/window_of_overton.gd"
)
const TAxisTimelineScript = preload(
	"res://addons/synaxes/scripts/pattern_space/t_axis_timeline.gd"
)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: int = 0
	failures += _expect(_test_passive_scrub_vs_reanchor(), "passive scrub vs reanchor")
	failures += _expect(_test_reanchor_envelope(), "reanchor envelope schema")
	failures += _expect(_test_admissibility_not_time(), "admissibility ≠ time")
	failures += _expect(_test_past_future_placement(), "past/future placement")
	if failures == 0:
		print("PASS: test_overton_t_axis (%d checks)" % 4)
		quit(0)
	else:
		printerr("FAIL: test_overton_t_axis (%d failures)" % failures)
		quit(1)


func _expect(ok: bool, label: String) -> int:
	if ok:
		print("  ok — ", label)
		return 0
	printerr("  FAIL — ", label)
	return 1


func _test_passive_scrub_vs_reanchor() -> bool:
	var stance: Dictionary = NavStanceScript.default_stance()
	stance = NavStanceScript.with_updates(stance, {"overton_anchor_id": "clo_root", "t_offset": 0.0})
	var scrubbed: float = TAxisTimelineScript.scrub(float(stance.get("t_offset", 0.0)), -0.4)
	if scrubbed >= 0.0:
		return false
	# Scrub must not change anchor id.
	if str(stance.get("overton_anchor_id", "")) != "clo_root":
		return false
	return true


func _test_reanchor_envelope() -> bool:
	var req: Dictionary = WindowOfOvertonScript.build_reanchor_request(
		"clo_target",
		"sha256:abc",
		{"lexicon": "ifa_odu", "family": "primary", "depth": 2},
		{"kind": "person", "id": "tester"},
		{"row_addr": [0, 1], "col_addr": [1, 0]}
	)
	if str(req.get("parent_closure_id", "")) != "clo_target":
		return false
	var response := {
		"ok": true,
		"seed_fingerprint": "fp_1",
		"reanchor_provenance": {
			"schema": WindowOfOvertonScript.SCHEMA_REANCHOR,
			"parent_closure_id": "clo_target",
			"parent_content_hash": "sha256:abc",
			"seed_fingerprint": "fp_1",
			"stfxl_op": "branch",
		},
	}
	var hud: Dictionary = WindowOfOvertonScript.apply_reanchor_response(
		WindowOfOvertonScript.empty_hud(),
		response
	)
	if int(hud.get("reanchor_depth", 0)) != 1:
		return false
	if str(hud.get("anchor_id", "")) != "clo_target":
		return false
	return true


func _test_admissibility_not_time() -> bool:
	var past_excluded := {
		"visual_state": "hard_excluded",
		"provisional": {"synthesis_eligible": false},
	}
	var future_ok := {
		"visual_state": "provisional",
		"provisional": {"synthesis_eligible": true},
	}
	if WindowOfOvertonScript.is_safe_constellation(past_excluded):
		return false
	if not WindowOfOvertonScript.is_forbidden_nebula(past_excluded):
		return false
	if not WindowOfOvertonScript.is_safe_constellation(future_ok):
		return false
	return true


func _test_past_future_placement() -> bool:
	var closures: Array = [
		{"closure_id": "now", "created_at": "2026-06-15", "time_window": {"start": "2026-06-15", "end": "2026-06-15"}},
		{"closure_id": "past", "created_at": "2025-01-01", "time_window": {"start": "2025-01-01", "end": "2025-01-01"}},
		{"closure_id": "future", "created_at": "2027-01-01", "time_window": {"start": "2027-01-01", "end": "2027-01-01"}},
	]
	var rows: Array = TAxisTimelineScript.place_on_t_axis(closures, "now", 0.0, 86400.0 * 400.0)
	var by_id: Dictionary = {}
	for row_any in rows:
		by_id[str(row_any.get("closure_id", ""))] = row_any
	if float(by_id["now"].get("t", 1.0)) != 0.0:
		return false
	if float(by_id["past"].get("t", 0.0)) >= 0.0:
		return false
	if float(by_id["future"].get("t", 0.0)) <= 0.0:
		return false
	return true
