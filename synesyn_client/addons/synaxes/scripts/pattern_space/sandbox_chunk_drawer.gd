extends RefCounted
## Inspector "Chunk Members" drawer + Unfold target helpers for CDCP chunks.

const ChunkAggregatorScript = preload(
	"res://addons/synaxes/scripts/pattern_space/chunk_aggregator.gd"
)
const SandboxHubBridgeScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_hub_bridge.gd"
)


static func member_rows(
	entity: Dictionary,
	weights_by_id: Dictionary,
	meta_by_id: Dictionary
) -> Array:
	var rows: Array = []
	var members: Array = entity.get("member_ids", []) if typeof(entity.get("member_ids", [])) == TYPE_ARRAY else []
	for mid_any in members:
		var mid: String = str(mid_any).strip_edges()
		if mid.is_empty():
			continue
		var weight: Dictionary = weights_by_id.get(mid, {}) if typeof(weights_by_id.get(mid, {})) == TYPE_DICTIONARY else {}
		var effective: Dictionary = weight.get("effective", {}) if typeof(weight.get("effective", {})) == TYPE_DICTIONARY else {}
		var meta: Dictionary = meta_by_id.get(mid, {}) if typeof(meta_by_id.get(mid, {})) == TYPE_DICTIONARY else {}
		rows.append({
			"closure_id": mid,
			"title": SandboxHubBridgeScript.short_display_name(mid, meta),
			"magnitude": float(effective.get("magnitude", 0.0)),
			"visual_state": str(weight.get("visual_state", "")),
		})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("magnitude", 0.0)) > float(b.get("magnitude", 0.0))
	)
	return rows


static func unfold_target(entity: Dictionary, current_z: float) -> Dictionary:
	## Same contract as ChunkAggregator.drill_down_target — keep one entry point for UI.
	return ChunkAggregatorScript.drill_down_target(entity, current_z)


static func summary_label(entity: Dictionary) -> String:
	var badge: String = str(entity.get("badge", "")).strip_edges()
	if not badge.is_empty():
		return "Chunk · %s" % badge
	var count_n: int = int(entity.get("count", 0))
	var max_m: float = float(entity.get("effective_magnitude", 0.0))
	return "Chunk · %d · max M=%.2f" % [count_n, max_m]
