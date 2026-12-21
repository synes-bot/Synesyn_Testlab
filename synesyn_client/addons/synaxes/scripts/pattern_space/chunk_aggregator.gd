@tool
extends RefCounted
## CDCP four-entity chunking for multiplane Z navigation (ADR-0036).
## Ranks by effective Weight; hard-excluded closures stay out of synthesis chunks.

class_name ChunkAggregator

signal drill_down_requested(prefix_row: Array, prefix_col: Array, target_z: float)

const MAX_ENTITIES := 4
const ANCHOR_KEEP := 3


static func aggregate_focus_frame(
	weighted_closures: Array,
	*,
	occupancy_cells: Array = [],
	prefix_row: Array = [],
	prefix_col: Array = [],
	show_gated: bool = false
) -> Dictionary:
	## weighted_closures: Array of Dictionaries from WeightVectorEngine.compute_from_signals
	var synthesis: Array = []
	var quarantined: Array = []
	for item_any in weighted_closures:
		if typeof(item_any) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = item_any
		var visual: String = str(item.get("visual_state", ""))
		if visual == "hard_excluded":
			if show_gated:
				quarantined.append(item)
			continue
		synthesis.append(item)

	synthesis.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _rank_key(a) > _rank_key(b)
	)

	var entities: Array = []
	if synthesis.size() <= MAX_ENTITIES:
		for item in synthesis:
			entities.append(_entity_from_closure(item))
	elif not occupancy_cells.is_empty():
		entities = _partition_by_occupancy(synthesis, occupancy_cells, prefix_row, prefix_col)
	else:
		entities = _top_anchors_plus_summary(synthesis, prefix_row, prefix_col)

	return {
		"entities": entities,
		"quarantined_count": quarantined.size(),
		"quarantined": quarantined if show_gated else [],
		"total_synthesis": synthesis.size(),
		"chunked": synthesis.size() > MAX_ENTITIES,
		"prefix_row": prefix_row,
		"prefix_col": prefix_col,
	}


static func drill_down_target(entity: Dictionary, current_z: float) -> Dictionary:
	var prefix_row: Array = entity.get("prefix_row", []) if typeof(entity.get("prefix_row", [])) == TYPE_ARRAY else []
	var prefix_col: Array = entity.get("prefix_col", []) if typeof(entity.get("prefix_col", [])) == TYPE_ARRAY else []
	var target_z: float = clampf(current_z - 0.22, 0.0, 1.0)
	if bool(entity.get("is_singular", false)):
		target_z = 0.0
	return {
		"prefix_row": prefix_row,
		"prefix_col": prefix_col,
		"target_z": target_z,
		"closure_id": str(entity.get("closure_id", "")),
	}


static func _rank_key(item: Dictionary) -> float:
	var effective: Dictionary = item.get("effective", {}) if typeof(item.get("effective", {})) == TYPE_DICTIONARY else {}
	var magnitude: float = float(effective.get("magnitude", 0.0))
	var human_bonus: float = 0.001 if bool(effective.get("has_human_override", false)) else 0.0
	return magnitude + human_bonus


static func _entity_from_closure(item: Dictionary) -> Dictionary:
	var effective: Dictionary = item.get("effective", {}) if typeof(item.get("effective", {})) == TYPE_DICTIONARY else {}
	var provisional: Dictionary = item.get("provisional", {}) if typeof(item.get("provisional", {})) == TYPE_DICTIONARY else {}
	return {
		"kind": "closure",
		"is_singular": true,
		"closure_id": str(item.get("closure_id", "")),
		"member_ids": [str(item.get("closure_id", ""))],
		"count": 1,
		"effective_magnitude": float(effective.get("magnitude", 0.0)),
		"dominant_factor": str(provisional.get("dominant_factor", "none")),
		"visual_state": str(item.get("visual_state", "provisional")),
		"prefix_row": [],
		"prefix_col": [],
		"weight": item,
	}


static func _top_anchors_plus_summary(synthesis: Array, prefix_row: Array, prefix_col: Array) -> Array:
	var entities: Array = []
	var remain: Array = []
	for i in range(synthesis.size()):
		if i < ANCHOR_KEEP:
			entities.append(_entity_from_closure(synthesis[i]))
		else:
			remain.append(synthesis[i])
	if not remain.is_empty():
		entities.append(_summary_chunk(remain, prefix_row, prefix_col))
	return entities


static func _partition_by_occupancy(
	synthesis: Array,
	occupancy_cells: Array,
	prefix_row: Array,
	prefix_col: Array
) -> Array:
	## Prefer up to 4 non-empty occupancy cells as coherent sub-chunks.
	var cells: Array = occupancy_cells.duplicate()
	cells.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("count", 0)) > int(b.get("count", 0))
	)
	var entities: Array = []
	var used_ids: Dictionary = {}
	for i in range(mini(MAX_ENTITIES, cells.size())):
		var cell: Dictionary = cells[i]
		var members: Array = []
		# Occupancy cells are anonymous counts; assign highest-weight unused closures.
		var need: int = maxi(1, int(cell.get("count", 1)))
		for item_any in synthesis:
			if members.size() >= need:
				break
			var item: Dictionary = item_any
			var cid: String = str(item.get("closure_id", ""))
			if used_ids.has(cid):
				continue
			used_ids[cid] = true
			members.append(item)
		if members.is_empty():
			continue
		if members.size() == 1:
			entities.append(_entity_from_closure(members[0]))
		else:
			var child_prefix_row: Array = prefix_row.duplicate()
			var child_prefix_col: Array = prefix_col.duplicate()
			child_prefix_row.append(int(cell.get("row", 0)))
			child_prefix_col.append(int(cell.get("col", 0)))
			entities.append(_summary_chunk(members, child_prefix_row, child_prefix_col))
	# Leftovers fold into last entity or a residual summary if room.
	var leftover: Array = []
	for item_any in synthesis:
		var item: Dictionary = item_any
		var cid: String = str(item.get("closure_id", ""))
		if not used_ids.has(cid):
			leftover.append(item)
	if not leftover.is_empty():
		if entities.size() < MAX_ENTITIES:
			entities.append(_summary_chunk(leftover, prefix_row, prefix_col))
		elif not entities.is_empty():
			var last: Dictionary = entities[entities.size() - 1]
			var merged_ids: Array = last.get("member_ids", []) if typeof(last.get("member_ids", [])) == TYPE_ARRAY else []
			for item in leftover:
				merged_ids.append(str(item.get("closure_id", "")))
			last["member_ids"] = merged_ids
			last["count"] = merged_ids.size()
			last["kind"] = "manifold_summary"
			last["is_singular"] = false
	return entities


static func _summary_chunk(members: Array, prefix_row: Array, prefix_col: Array) -> Dictionary:
	var ids: Array = []
	var mag_sum: float = 0.0
	var mag_max: float = 0.0
	var dominant_counts: Dictionary = {}
	for item_any in members:
		var item: Dictionary = item_any
		ids.append(str(item.get("closure_id", "")))
		var effective: Dictionary = item.get("effective", {}) if typeof(item.get("effective", {})) == TYPE_DICTIONARY else {}
		var mag: float = float(effective.get("magnitude", 0.0))
		mag_sum += mag
		mag_max = maxf(mag_max, mag)
		var provisional: Dictionary = item.get("provisional", {}) if typeof(item.get("provisional", {})) == TYPE_DICTIONARY else {}
		var factor: String = str(provisional.get("dominant_factor", "none"))
		dominant_counts[factor] = int(dominant_counts.get(factor, 0)) + 1
	var dominant: String = "none"
	var best: int = -1
	for key in dominant_counts.keys():
		var count: int = int(dominant_counts[key])
		if count > best:
			best = count
			dominant = str(key)
	return {
		"kind": "manifold_summary",
		"is_singular": false,
		"closure_id": "",
		"member_ids": ids,
		"count": ids.size(),
		"effective_magnitude": mag_max,
		"aggregate_magnitude": mag_sum / float(maxi(1, ids.size())),
		"dominant_factor": dominant,
		"visual_state": "provisional",
		"prefix_row": prefix_row,
		"prefix_col": prefix_col,
		"badge": "%d · max M=%.2f" % [ids.size(), mag_max],
	}
