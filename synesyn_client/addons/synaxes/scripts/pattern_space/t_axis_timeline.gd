@tool
extends RefCounted
## Bidirectional T-axis scrubbing (ADR-0037).
## Passive scrub reveals archival Past (T<0) and projected Future (T>0) with
## zero provenance mutation. Relocating Now is WindowOfOverton / Lever 4.

class_name TAxisTimeline


static func temporal_score(closure_meta: Dictionary, anchor_unix: float = -1.0) -> float:
	## Returns signed offset seconds relative to anchor (negative = Past).
	var stamp: float = _resolve_timestamp(closure_meta)
	var anchor: float = anchor_unix
	if anchor < 0.0:
		anchor = Time.get_unix_time_from_system()
	return stamp - anchor


static func normalised_t(
	closure_meta: Dictionary,
	anchor_unix: float,
	span_seconds: float
) -> float:
	var span: float = maxf(absf(span_seconds), 1.0)
	var raw: float = temporal_score(closure_meta, anchor_unix)
	return clampf(raw / span, -1.0, 1.0)


static func place_on_t_axis(
	closures: Array,
	anchor_id: String,
	t_offset: float,
	span_seconds: float = 86400.0 * 30.0
) -> Array:
	## Build placement rows: {closure_id, t, pole, dimmed, source}.
	var anchor_unix: float = Time.get_unix_time_from_system()
	for item_any in closures:
		if typeof(item_any) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = item_any
		if str(item.get("closure_id", "")) == anchor_id:
			anchor_unix = _resolve_timestamp(item)
			break
	var rows: Array = []
	for item_any2 in closures:
		if typeof(item_any2) != TYPE_DICTIONARY:
			continue
		var meta: Dictionary = item_any2
		var cid: String = str(meta.get("closure_id", "")).strip_edges()
		if cid.is_empty():
			continue
		var t_val: float = 0.0
		if cid == anchor_id:
			t_val = 0.0
		else:
			t_val = normalised_t(meta, anchor_unix, span_seconds)
		var dist: float = absf(t_val - t_offset)
		rows.append({
			"closure_id": cid,
			"t": t_val,
			"pole": _pole_for(t_val, cid == anchor_id),
			"dimmed": dist > 0.45,
			"source": str(meta.get("temporal_source", "created_at")),
			"is_anchor": cid == anchor_id,
		})
	return rows


static func scrub(t_current: float, delta: float) -> float:
	## Passive camera scrub — never mutates provenance.
	return clampf(t_current + delta, -1.0, 1.0)


static func _pole_for(t_val: float, is_anchor: bool) -> String:
	if is_anchor or absf(t_val) <= 0.02:
		return "Now"
	if t_val < 0.0:
		return "Past"
	return "Future"


static func _resolve_timestamp(meta: Dictionary) -> float:
	var tw: Variant = meta.get("time_window", null)
	if typeof(tw) == TYPE_DICTIONARY:
		var start_s: String = str(tw.get("start", "")).strip_edges()
		if not start_s.is_empty():
			var parsed: int = _parse_ymd(start_s)
			if parsed > 0:
				return float(parsed)
	var created: String = str(meta.get("created_at", "")).strip_edges()
	if not created.is_empty():
		# Accept ISO-ish "YYYY-MM-DD..." by taking date portion.
		var date_part: String = created.substr(0, mini(10, created.length()))
		var parsed_c: int = _parse_ymd(date_part)
		if parsed_c > 0:
			return float(parsed_c)
	var seq: int = int(meta.get("seq", 0))
	if seq > 0:
		return float(seq)
	return Time.get_unix_time_from_system()


static func _parse_ymd(ymd: String) -> int:
	## Returns unix seconds for YYYY-MM-DD, or 0 on failure.
	var parts: PackedStringArray = ymd.split("-")
	if parts.size() < 3:
		return 0
	var year: int = int(parts[0])
	var month: int = int(parts[1])
	var day: int = int(parts[2])
	if year < 1970 or month < 1 or month > 12 or day < 1 or day > 31:
		return 0
	return int(Time.get_unix_time_from_datetime_dict({
		"year": year,
		"month": month,
		"day": day,
		"hour": 0,
		"minute": 0,
		"second": 0,
	}))
