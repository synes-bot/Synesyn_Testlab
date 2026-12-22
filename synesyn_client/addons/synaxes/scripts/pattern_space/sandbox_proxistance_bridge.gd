extends RefCounted
## Reanchor / lineage action helpers extracted from weight_axis_sandbox (line budget).

const WindowOfOvertonScript = preload(
	"res://addons/synaxes/scripts/pattern_space/window_of_overton.gd"
)
const ProxistanceOperatorScript = preload(
	"res://addons/synaxes/scripts/pattern_space/proxistance_operator.gd"
)
const YAxisStratifierScript = preload(
	"res://addons/synaxes/scripts/pattern_space/y_axis_stratifier.gd"
)
const NavStanceScript = preload(
	"res://addons/synaxes/scripts/pattern_space/nav_stance.gd"
)


static func run_reanchor(host: Node) -> void:
	if str(host._selected_closure_id).is_empty():
		return
	var selected_id: String = str(host._selected_closure_id)
	var meta: Dictionary = host._meta_by_id.get(selected_id, {}) if typeof(host._meta_by_id.get(selected_id, {})) == TYPE_DICTIONARY else {}
	var req: Dictionary = WindowOfOvertonScript.build_reanchor_request(
		selected_id,
		str(meta.get("content_hash", "sha256:local")),
		host._seed_spec,
		{"kind": "person", "id": host.actor_id, "label": host.actor_label},
		{
			"row_addr": meta.get("row_addr", []),
			"col_addr": meta.get("col_addr", []),
		}
	)
	var response: Dictionary = {"ok": true, "seed_fingerprint": "local_fp", "reanchor_provenance": {}}
	if host.hub != null and host.hub.has_method("closure_reanchor"):
		response = await host.hub.closure_reanchor(req)
	else:
		response = {
			"ok": true,
			"seed_fingerprint": "offline_%s" % selected_id,
			"reanchor_provenance": {
				"schema": WindowOfOvertonScript.SCHEMA_REANCHOR,
				"parent_closure_id": selected_id,
				"parent_content_hash": str(meta.get("content_hash", "sha256:local")),
				"parent_address": req.get("parent_address", {}),
				"seed_fingerprint": "offline_%s" % selected_id,
				"stfxl_op": "branch",
			},
		}
	if not bool(response.get("ok", false)):
		if host._status_label:
			host._status_label.text = "Reanchor failed: %s" % str(response.get("error", response.get("detail", "unknown")))
		return
	host._overton = WindowOfOvertonScript.apply_reanchor_response(host._overton, response)
	host._stance = ProxistanceOperatorScript.recontextualise_commit_updates(
		host._stance,
		selected_id,
		str(response.get("seed_fingerprint", "")),
		int(host._overton.get("reanchor_depth", 0))
	)
	if host._t_slider:
		host._t_slider.set_value_no_signal(0.0)
	if host._y_slider:
		host._y_slider.set_value_no_signal(0.0)
	host._refresh_axis_labels()
	host._rebuild_visuals()
	host.reanchor_committed.emit(response.get("reanchor_provenance", {}) if typeof(response.get("reanchor_provenance", {})) == TYPE_DICTIONARY else {})
	host.stance_changed.emit(host.get_stance())


static func run_lineage(host: Node) -> void:
	if str(host._selected_closure_id).is_empty():
		return
	var selected_id: String = str(host._selected_closure_id)
	var meta: Dictionary = host._meta_by_id.get(selected_id, {}) if typeof(host._meta_by_id.get(selected_id, {})) == TYPE_DICTIONARY else {}
	var row_addr: Array = meta.get("row_addr", [0, 1]) if typeof(meta.get("row_addr", [])) == TYPE_ARRAY else [0, 1]
	var col_addr: Array = meta.get("col_addr", [1, 0]) if typeof(meta.get("col_addr", [])) == TYPE_ARRAY else [1, 0]
	if row_addr.is_empty():
		row_addr = [0, 1]
	if col_addr.is_empty():
		col_addr = [1, 0]
	var req: Dictionary = YAxisStratifierScript.lineage_request(row_addr, col_addr, host._seed_spec, true)
	var response: Dictionary = {"ok": true, "steps": []}
	if host.hub != null and host.hub.has_method("closure_lineage"):
		response = await host.hub.closure_lineage(req)
	else:
		response = {
			"ok": true,
			"steps": [
				{"level": 0, "row_digit": int(row_addr[0]), "col_digit": int(col_addr[0]), "seed_entry": 1, "cumulative_sign": 1},
			],
			"twins": {"antipode": {"row_addr": [3, 2], "col_addr": [2, 3]}, "row_twins": []},
		}
	if not bool(response.get("ok", false)):
		if host._status_label:
			host._status_label.text = "Lineage failed: %s" % str(response.get("error", "unknown"))
		return
	var steps: Array = response.get("steps", []) if typeof(response.get("steps", [])) == TYPE_ARRAY else []
	host._lineage_by_id[selected_id] = steps
	host._stance = NavStanceScript.with_updates(host._stance, {"y_stratum": -0.75})
	if host._y_slider:
		host._y_slider.set_value_no_signal(-0.75)
	if host._status_label:
		host._status_label.text = "Lineage steps: %d (Deep/Ayé)" % steps.size()
	host._refresh_axis_labels()
	host._rebuild_visuals()
	host.stance_changed.emit(host.get_stance())
