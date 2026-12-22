extends Node
## Hub connect + signal corpus load/merge for Weight Axis sandbox (keeps sandbox under line limit).

const WeightVectorEngineScript = preload(
	"res://addons/synaxes/scripts/pattern_space/weight_vector_engine.gd"
)
const DualGridControllerScript = preload(
	"res://addons/synaxes/scripts/pattern_space/dual_grid_controller.gd"
)
const NavStanceScript = preload(
	"res://addons/synaxes/scripts/pattern_space/nav_stance.gd"
)
const SandboxHubBridgeScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_hub_bridge.gd"
)

var host: Node = null


func configure(host_control: Node) -> void:
	host = host_control


func bootstrap() -> void:
	if host == null:
		return
	if host.hub == null:
		host.hub = SandboxHubBridgeScript.create_hub_client(host)
	await connect_and_load_hub(false)


func connect_and_load_hub(force_reload: bool = true) -> Dictionary:
	if host == null:
		return {"ok": false, "error": "host missing"}
	if host.hub == null:
		host.hub = SandboxHubBridgeScript.create_hub_client(host)
	if host.hub == null:
		_notify("Hub client unavailable — offline fixtures only.", true)
		return {"ok": false, "error": "hub client unavailable"}
	var base: String = SandboxHubBridgeScript.hub_base_url(host.hub)
	if not host.hub.has_method("stfx_store_list_closures"):
		_notify("Hub offline — stfx endpoints missing.", true)
		return {"ok": false, "error": "stfx endpoints missing"}
	var probe: Dictionary = await host.hub.stfx_store_list_closures()
	if not bool(probe.get("ok", false)):
		_notify("Hub offline (%s) — working offline." % base, true)
		_set_hub_ui(false, base)
		return probe
	_set_hub_ui(true, base)
	if force_reload or host._weights_by_id.is_empty():
		var loaded: Dictionary = await load_from_hub()
		var count_n: int = int(loaded.get("count", host._weights_by_id.size()))
		_notify("Hub connected · %d closures" % count_n, false)
		return loaded
	_notify("Hub connected · %s" % base, false)
	return {"ok": true, "count": host._weights_by_id.size()}


func load_from_hub() -> Dictionary:
	if host == null or host.hub == null or not host.hub.has_method("stfx_store_list_closures"):
		return {"ok": false, "error": "hub client unavailable"}
	var listed: Dictionary = await host.hub.stfx_store_list_closures()
	if not bool(listed.get("ok", false)):
		return listed
	var closures: Array = listed.get("closures", []) if typeof(listed.get("closures", [])) == TYPE_ARRAY else []
	var ids: Array = []
	var listed_by_id: Dictionary = {}
	for item_any in closures:
		if typeof(item_any) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = item_any
		var cid: String = String(item.get("closure_id", "")).strip_edges()
		if cid.is_empty():
			continue
		ids.append(cid)
		listed_by_id[cid] = item
	return await load_closure_ids(ids, true, listed_by_id)


func load_closure_ids(
	closure_ids: Array,
	replace_all: bool = true,
	listed_by_id: Dictionary = {}
) -> Dictionary:
	if host == null or host.hub == null or not host.hub.has_method("stfx_store_get_closure_signals_batch"):
		return {"ok": false, "error": "hub client unavailable"}
	var batch: Dictionary = await host.hub.stfx_store_get_closure_signals_batch(closure_ids)
	if not bool(batch.get("ok", false)):
		return batch
	var signals_list: Array = batch.get("signals", []) if typeof(batch.get("signals", [])) == TYPE_ARRAY else []
	var ascriptions_map: Dictionary = {}
	for signals_any in signals_list:
		if typeof(signals_any) != TYPE_DICTIONARY:
			continue
		var cid: String = String(signals_any.get("closure_id", "")).strip_edges()
		if cid.is_empty():
			continue
		var listed: Dictionary = {"ok": true, "ascriptions": []}
		if host.hub.has_method("stfx_store_list_ascriptions"):
			# Empty kind → weight_override + quarantine history for the sandbox.
			listed = await host.hub.stfx_store_list_ascriptions(cid, "")
		ascriptions_map[cid] = listed.get("ascriptions", []) if typeof(listed.get("ascriptions", [])) == TYPE_ARRAY else []
	return await apply_signal_fixtures(signals_list, ascriptions_map, replace_all, listed_by_id)


func refresh_closure_ids(closure_ids: Array) -> Dictionary:
	return await load_closure_ids(closure_ids, false)


func apply_signal_fixtures(
	signals_list: Array,
	ascriptions_map: Dictionary = {},
	replace_all: bool = true,
	listed_by_id: Dictionary = {}
) -> Dictionary:
	if host == null:
		return {"ok": false, "error": "host missing"}
	if replace_all:
		host._signals_by_id.clear()
		host._ascriptions_by_id.clear()
		host._weights_by_id.clear()
		host._meta_by_id.clear()
		host._listed_by_id.clear()
	for signals_any in signals_list:
		if typeof(signals_any) != TYPE_DICTIONARY:
			continue
		var signals: Dictionary = signals_any
		var cid: String = String(signals.get("closure_id", "")).strip_edges()
		if cid.is_empty():
			continue
		host._signals_by_id[cid] = signals
		var ascriptions: Array = ascriptions_map.get(cid, []) if typeof(ascriptions_map.get(cid, [])) == TYPE_ARRAY else []
		host._ascriptions_by_id[cid] = ascriptions
		var active: Dictionary = WeightVectorEngineScript.active_weight_override_from_ascriptions(ascriptions)
		var quarantined: bool = WeightVectorEngineScript.is_human_quarantined_from_ascriptions(ascriptions)
		host._weights_by_id[cid] = WeightVectorEngineScript.compute_from_signals(
			signals, {}, active, quarantined
		)
		var listed_row: Dictionary = listed_by_id.get(cid, {}) if typeof(listed_by_id.get(cid, {})) == TYPE_DICTIONARY else {}
		if not listed_row.is_empty():
			host._listed_by_id[cid] = listed_row
		host._meta_by_id[cid] = SandboxHubBridgeScript.enrich_meta_from_signals(signals, listed_row)
		if not host._xyz_by_id.has(cid):
			var idx: int = host._xyz_by_id.size()
			host._xyz_by_id[cid] = DualGridControllerScript.fallback_pattern_xyz(cid, idx)
	if str(host._stance.get("overton_anchor_id", "")).is_empty() and not host._weights_by_id.is_empty():
		var first_id: String = String(host._weights_by_id.keys()[0])
		host._stance = NavStanceScript.with_updates(host._stance, {"overton_anchor_id": first_id})
		host._overton["anchor_id"] = first_id
	if host.has_method("_refresh_occupancy_window"):
		await host._refresh_occupancy_window()
	if host.has_method("_rebuild_visuals"):
		host._rebuild_visuals()
	if host.has_method("_update_status"):
		host._update_status()
	if host.has_method("_refresh_axis_labels"):
		host._refresh_axis_labels()
	return {"ok": true, "count": host._weights_by_id.size(), "weights": host._weights_by_id.duplicate(true)}


func _notify(message: String, is_error: bool = false) -> void:
	if host == null:
		return
	if host._status_label:
		host._status_label.text = message
	if host._hud and host._hud.has_method("show_toast"):
		host._hud.show_toast(message, is_error)
	elif host._hud and host._hud.has_method("set_telemetry"):
		host._hud.set_telemetry("• %s" % message)


func _set_hub_ui(is_connected: bool, base_url: String) -> void:
	if host and host._hud and host._hud.has_method("set_hub_connected"):
		host._hud.set_hub_connected(is_connected, base_url)
	if host and host._sense and host._sense.has_method("refresh_hub_workspace_label"):
		host._sense.refresh_hub_workspace_label()
