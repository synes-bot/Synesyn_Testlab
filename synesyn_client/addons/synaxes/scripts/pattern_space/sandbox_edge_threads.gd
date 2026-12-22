extends RefCounted
## Calm Nordic ink threads for focused relational outbound/inbound edges.

const SynAxesThemeScript = preload("res://scripts/synaxes_theme.gd")
const SandboxVisualsScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_visuals.gd"
)


static func neighbor_jump_rows(relational: Dictionary) -> Array:
	## Flatten outbound/inbound into Inspector jump-link rows.
	var rows: Array = []
	_append_edge_rows(rows, relational.get("outbound", []), "outbound")
	_append_edge_rows(rows, relational.get("inbound", []), "inbound")
	return rows


static func _append_edge_rows(rows: Array, edges_any: Variant, fallback_dir: String) -> void:
	if typeof(edges_any) != TYPE_ARRAY:
		return
	for edge_any in edges_any:
		if typeof(edge_any) != TYPE_DICTIONARY:
			continue
		var edge: Dictionary = edge_any
		var direction: String = str(edge.get("direction", fallback_dir)).strip_edges()
		var rel_type: String = str(edge.get("type", edge.get("relation", ""))).strip_edges()
		var from_id: String = str(edge.get("from", "")).strip_edges()
		var to_id: String = str(edge.get("to", "")).strip_edges()
		var peer_id: String = to_id if direction == "outbound" else from_id
		if peer_id.is_empty():
			peer_id = to_id if not to_id.is_empty() else from_id
		if peer_id.is_empty():
			continue
		var arrow: String = "→" if direction == "outbound" else "←"
		var type_bit: String = rel_type if not rel_type.is_empty() else "related"
		rows.append({
			"peer_id": peer_id,
			"direction": direction,
			"type": rel_type,
			"label": "%s %s" % [arrow, type_bit],
			"from": from_id,
			"to": to_id,
		})


static func closure_peer_ids(relational: Dictionary) -> Array:
	var peers: Dictionary = {}
	for row_any in neighbor_jump_rows(relational):
		var peer_id: String = str(row_any.get("peer_id", "")).strip_edges()
		if not peer_id.is_empty():
			peers[peer_id] = true
	for key in ["connected_closure_ids", "shared_source_closure_ids"]:
		var ids_any: Variant = relational.get(key, [])
		if typeof(ids_any) != TYPE_ARRAY:
			continue
		for id_any in ids_any:
			var cid: String = str(id_any).strip_edges()
			if not cid.is_empty():
				peers[cid] = true
	return peers.keys()


static func spawn_focus_threads(
	parent: Node3D,
	from_pos: Vector3,
	peer_positions: Dictionary,
	relational: Dictionary
) -> Array:
	## Spawn subtle curved ink threads; returns MeshInstance3D nodes to track.
	var spawned: Array = []
	var rows: Array = neighbor_jump_rows(relational)
	var seen: Dictionary = {}
	for row_any in rows:
		var peer_id: String = str(row_any.get("peer_id", "")).strip_edges()
		if peer_id.is_empty() or seen.has(peer_id):
			continue
		if not peer_positions.has(peer_id):
			continue
		seen[peer_id] = true
		var to_pos: Vector3 = peer_positions[peer_id]
		var direction: String = str(row_any.get("direction", "outbound"))
		var parts: Array = make_curved_thread(from_pos, to_pos, direction == "inbound")
		for part_any in parts:
			var part: MeshInstance3D = part_any
			parent.add_child(part)
			spawned.append(part)
	return spawned


static func make_curved_thread(from_pos: Vector3, to_pos: Vector3, inbound: bool = false) -> Array:
	## Approximate a calm quadratic arc with short ink segments.
	if from_pos.distance_to(to_pos) < 0.08:
		return []
	var mid: Vector3 = (from_pos + to_pos) * 0.5
	var lift: float = clampf(from_pos.distance_to(to_pos) * 0.18, 0.35, 1.6)
	mid += Vector3(0.0, lift, 0.0)
	var ink: Color = SynAxesThemeScript.color_ink_secondary()
	ink.a = 0.42 if inbound else 0.55
	if inbound:
		ink = SynAxesThemeScript.color_relational()
		ink.a = 0.38
	var parts: Array = []
	var steps: int = 6
	var prev: Vector3 = from_pos
	for i in range(1, steps + 1):
		var t: float = float(i) / float(steps)
		var a: Vector3 = from_pos.lerp(mid, t)
		var b: Vector3 = mid.lerp(to_pos, t)
		var point: Vector3 = a.lerp(b, t)
		var seg := MeshInstance3D.new()
		seg.name = "RelationThreadSeg"
		var box := BoxMesh.new()
		var dist: float = prev.distance_to(point)
		box.size = Vector3(0.028, 0.028, maxf(dist, 0.04))
		seg.mesh = box
		var mat := StandardMaterial3D.new()
		mat.albedo_color = ink
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.render_priority = 1
		seg.material_override = mat
		var center: Vector3 = (prev + point) * 0.5
		SandboxVisualsScript.orient_bar_safe(seg, center, point)
		parts.append(seg)
		prev = point
	return parts
