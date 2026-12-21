extends RefCounted
## Hub bootstrap + status helpers for Weight Axis sandbox cold launches.

const HubSubstrateClientScript = preload(
	"res://addons/synesyn_core/scripts/hub_substrate_client.gd"
)

const DEFAULT_HUB_HINT := "http://127.0.0.1:17777"


static func create_hub_client(host: Node) -> Object:
	if host == null:
		return null
	var client: Object = HubSubstrateClientScript.new()
	host.add_child(client)
	if client.has_method("configure_from_runtime_config"):
		client.configure_from_runtime_config()
	return client


static func hub_base_url(hub_client: Object) -> String:
	if hub_client == null:
		return DEFAULT_HUB_HINT
	return str(hub_client.get("base_url")).strip_edges()


static func short_display_name(closure_id: String, meta: Dictionary = {}) -> String:
	## Prefer human title; otherwise strip clo_ / clo_e2e_ noise for readable labels.
	var title: String = str(meta.get("title", "")).strip_edges()
	if not title.is_empty():
		return title
	var cid: String = String(closure_id).strip_edges()
	if cid.begins_with("clo_e2e_"):
		return cid.substr(8)
	if cid.begins_with("clo_"):
		return cid.substr(4)
	return cid


static func enrich_meta_from_signals(signals: Dictionary, listed: Dictionary = {}) -> Dictionary:
	## Map live Hub stfx.closure_signals.v1 (+ optional list_closures row) into navigation meta.
	var cid: String = String(signals.get("closure_id", "")).strip_edges()
	var prov: Dictionary = {}
	if typeof(signals.get("provenance_signals", null)) == TYPE_DICTIONARY:
		prov = signals["provenance_signals"]
	var orientation: Dictionary = {}
	if typeof(signals.get("orientation", null)) == TYPE_DICTIONARY:
		orientation = signals["orientation"]
	elif typeof(listed.get("orientation", null)) == TYPE_DICTIONARY:
		orientation = listed["orientation"]
	elif signals.has("quadrant") or listed.has("quadrant"):
		orientation = {"quadrant": signals.get("quadrant", listed.get("quadrant", ""))}
	var created: String = str(signals.get("created_at", "")).strip_edges()
	if created.is_empty():
		created = str(prov.get("created_at", "")).strip_edges()
	if created.is_empty():
		created = str(listed.get("created_at", "")).strip_edges()
	var title: String = str(signals.get("title", "")).strip_edges()
	if title.is_empty():
		title = str(listed.get("title", "")).strip_edges()
	var time_window: Dictionary = {}
	if typeof(signals.get("time_window", null)) == TYPE_DICTIONARY:
		time_window = signals["time_window"]
	elif typeof(listed.get("time_window", null)) == TYPE_DICTIONARY:
		time_window = listed["time_window"]
	var digest: int = absi(int(cid.hash()))
	var seq: int = int(signals.get("seq", listed.get("seq", 0)))
	if seq <= 0:
		seq = 1 + (digest % 9000)
	# When Hub omits timestamps, spread synthetically across ±30 days so T×Y doesn't collapse.
	if created.is_empty():
		var day_offset: int = (digest % 61) - 30
		var unix_s: int = int(Time.get_unix_time_from_system()) + day_offset * 86400
		created = Time.get_datetime_string_from_unix_time(unix_s, true)
	# Stable Y quadrant when Hub omits orientation — keeps Multiplane from stacking at horizon.
	if orientation.is_empty() or str(orientation.get("quadrant", "")).strip_edges().is_empty():
		var quadrants: Array = ["A", "B", "C", "D"]
		orientation = {"quadrant": str(quadrants[digest % 4])}
	return {
		"closure_id": cid,
		"title": title,
		"orientation": orientation,
		"time_window": time_window,
		"created_at": created,
		"seq": seq,
		"content_hash": str(signals.get("content_hash", signals.get("hash", listed.get("content_hash", "")))),
		"row_addr": signals.get("row_addr", listed.get("row_addr", [])) if typeof(signals.get("row_addr", listed.get("row_addr", []))) == TYPE_ARRAY else [],
		"col_addr": signals.get("col_addr", listed.get("col_addr", [])) if typeof(signals.get("col_addr", listed.get("col_addr", []))) == TYPE_ARRAY else [],
	}
