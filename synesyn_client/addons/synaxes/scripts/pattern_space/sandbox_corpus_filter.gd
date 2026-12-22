extends RefCounted
## Compact corpus filter predicates for Weight Axis sandbox.

const WeightVectorEngineScript = preload(
	"res://addons/synaxes/scripts/pattern_space/weight_vector_engine.gd"
)

const MODE_ALL := "all"
const MODE_OVERRIDDEN := "overridden"
const MODE_EXCLUDED := "excluded"


static func default_state() -> Dictionary:
	return {"query": "", "mode": MODE_ALL}


static func normalize_state(raw: Dictionary) -> Dictionary:
	var out: Dictionary = default_state()
	out["query"] = str(raw.get("query", "")).strip_edges().to_lower()
	var mode_id: String = str(raw.get("mode", MODE_ALL)).strip_edges().to_lower()
	if mode_id in [MODE_ALL, MODE_OVERRIDDEN, MODE_EXCLUDED]:
		out["mode"] = mode_id
	return out


static func is_active(filter_state: Dictionary) -> bool:
	var state: Dictionary = normalize_state(filter_state)
	return (
		not str(state.get("query", "")).is_empty()
		or str(state.get("mode", MODE_ALL)) != MODE_ALL
	)


static func matches_closure(
	closure_id: String,
	weight: Dictionary,
	meta: Dictionary,
	filter_state: Dictionary,
	audit_on: bool = false
) -> bool:
	var state: Dictionary = normalize_state(filter_state)
	var mode_id: String = str(state.get("mode", MODE_ALL))
	var visual: String = str(weight.get("visual_state", ""))
	var effective: Dictionary = weight.get("effective", {}) if typeof(weight.get("effective", {})) == TYPE_DICTIONARY else {}
	var has_override: bool = bool(effective.get("has_human_override", false))
	var is_excluded: bool = visual == WeightVectorEngineScript.VISUAL_HARD_EXCLUDED
	if mode_id == MODE_OVERRIDDEN and not has_override:
		return false
	if mode_id == MODE_EXCLUDED:
		if not is_excluded:
			return false
	elif is_excluded and not audit_on and mode_id != MODE_ALL:
		# Non-audit views hide excluded unless explicitly filtering for them.
		pass
	var query: String = str(state.get("query", ""))
	if query.is_empty():
		return true
	var title: String = str(meta.get("title", "")).to_lower()
	var cid: String = String(closure_id).to_lower()
	return cid.find(query) >= 0 or title.find(query) >= 0


static func chunk_matches(
	entity: Dictionary,
	weights_by_id: Dictionary,
	meta_by_id: Dictionary,
	filter_state: Dictionary,
	audit_on: bool = false
) -> bool:
	if bool(entity.get("is_singular", false)):
		var cid: String = str(entity.get("closure_id", "")).strip_edges()
		var weight: Dictionary = weights_by_id.get(cid, {}) if typeof(weights_by_id.get(cid, {})) == TYPE_DICTIONARY else {}
		var meta: Dictionary = meta_by_id.get(cid, {}) if typeof(meta_by_id.get(cid, {})) == TYPE_DICTIONARY else {}
		return matches_closure(cid, weight, meta, filter_state, audit_on)
	var members: Array = entity.get("member_ids", []) if typeof(entity.get("member_ids", [])) == TYPE_ARRAY else []
	if members.is_empty():
		return true
	for mid_any in members:
		var mid: String = str(mid_any).strip_edges()
		var weight: Dictionary = weights_by_id.get(mid, {}) if typeof(weights_by_id.get(mid, {})) == TYPE_DICTIONARY else {}
		var meta: Dictionary = meta_by_id.get(mid, {}) if typeof(meta_by_id.get(mid, {})) == TYPE_DICTIONARY else {}
		if matches_closure(mid, weight, meta, filter_state, audit_on):
			return true
	return false
