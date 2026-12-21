extends RefCounted
## Passage excerpt + provenance/ascription breakdown for Inspector.

const SandboxHubBridgeScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_hub_bridge.gd"
)


static func provenance_lines(signals: Dictionary, listed_row: Dictionary = {}) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	var prov: Dictionary = {}
	if typeof(signals.get("provenance_signals", null)) == TYPE_DICTIONARY:
		prov = signals["provenance_signals"]
	var produced_by: String = str(prov.get("produced_by", listed_row.get("produced_by", ""))).strip_edges()
	if produced_by.is_empty() and typeof(listed_row.get("provenance", null)) == TYPE_DICTIONARY:
		produced_by = str(listed_row["provenance"].get("produced_by", "")).strip_edges()
	if produced_by.is_empty():
		produced_by = "(unknown)"
	lines.append("produced_by · %s" % produced_by)
	var created: String = str(prov.get("created_at", listed_row.get("created_at", ""))).strip_edges()
	if not created.is_empty():
		lines.append("created_at · %s" % created)
	var chain: bool = bool(prov.get("chain_complete", false))
	var human: bool = bool(prov.get("human_committed", false))
	lines.append("chain_complete · %s  ·  human_committed · %s" % [
		"yes" if chain else "no",
		"yes" if human else "no",
	])
	var resolved: Array = prov.get("resolved_source_ids", []) if typeof(prov.get("resolved_source_ids", [])) == TYPE_ARRAY else []
	if not resolved.is_empty():
		lines.append("sources · %s" % ", ".join(PackedStringArray(resolved.slice(0, mini(4, resolved.size())))))
	return lines


static func ascription_history_lines(ascriptions: Array) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if ascriptions.is_empty():
		lines.append("No human ascriptions yet.")
		return lines
	var shown: int = 0
	for asc_any in ascriptions:
		if typeof(asc_any) != TYPE_DICTIONARY:
			continue
		var asc: Dictionary = asc_any
		var kind: String = str(asc.get("kind", "")).strip_edges()
		var rationale: String = str(asc.get("rationale", "")).strip_edges()
		var by_any: Variant = asc.get("by", {})
		var by_label: String = ""
		if typeof(by_any) == TYPE_DICTIONARY:
			by_label = str(by_any.get("label", by_any.get("id", ""))).strip_edges()
		var payload: Dictionary = asc.get("payload", {}) if typeof(asc.get("payload", {})) == TYPE_DICTIONARY else {}
		var mag: float = float(payload.get("effective_magnitude", payload.get("magnitude", -1.0)))
		var mag_bit: String = ("M=%.2f" % mag) if mag >= 0.0 else kind
		var who: String = by_label if not by_label.is_empty() else "actor"
		var why: String = rationale if not rationale.is_empty() else "(no rationale)"
		lines.append("%s · %s · %s" % [mag_bit, who, why])
		shown += 1
		if shown >= 5:
			break
	return lines


static func passage_excerpt_from_listed(listed_row: Dictionary, meta: Dictionary = {}) -> String:
	for key in ["passage", "body", "text", "summary", "rationale", "excerpt"]:
		var text: String = str(listed_row.get(key, "")).strip_edges()
		if not text.is_empty():
			return _truncate(text, 900)
	var title: String = str(meta.get("title", listed_row.get("title", ""))).strip_edges()
	if not title.is_empty():
		return "Title only (no passage body on this Hub record):\n%s" % title
	return ""


static func offline_passage_fallback(closure_id: String, meta: Dictionary) -> String:
	var title: String = SandboxHubBridgeScript.short_display_name(closure_id, meta)
	return "Passage unavailable offline / not cached.\nClosure · %s" % title


static func chunk_ids_from_listed(listed_row: Dictionary, signals: Dictionary = {}) -> Array:
	var selected: Dictionary = {}
	if typeof(listed_row.get("selected", null)) == TYPE_DICTIONARY:
		selected = listed_row["selected"]
	elif typeof(signals.get("selected", null)) == TYPE_DICTIONARY:
		selected = signals["selected"]
	var ids: Array = selected.get("chunk_ids", []) if typeof(selected.get("chunk_ids", [])) == TYPE_ARRAY else []
	return ids


static func extract_chunk_text(chunk_payload: Dictionary) -> String:
	var chunk: Dictionary = chunk_payload.get("chunk", chunk_payload) if typeof(chunk_payload.get("chunk", null)) == TYPE_DICTIONARY else chunk_payload
	for key in ["text", "body", "summary", "content"]:
		var text: String = str(chunk.get(key, "")).strip_edges()
		if not text.is_empty():
			return _truncate(text, 900)
	return ""


static func _truncate(text: String, max_chars: int) -> String:
	if text.length() <= max_chars:
		return text
	return text.substr(0, max_chars - 1) + "…"
