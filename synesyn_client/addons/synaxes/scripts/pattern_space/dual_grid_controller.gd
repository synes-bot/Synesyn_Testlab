@tool
extends RefCounted
## Dual-grid coexistence: Closure Map (T,Y,Z,Weight) vs Pattern Space XYZ (ADR-0038).
## Neither grid overwrites the other; disagreement becomes a visual diagnostic.

class_name DualGridController

const NavStanceScript = preload(
	"res://addons/synaxes/scripts/pattern_space/nav_stance.gd"
)

const TENSION_SEMANTIC_CLOSE_STANCE_DISTANT := "semantic_close_stance_distant"
const TENSION_SEMANTIC_DISTANT_HIGH_WEIGHT := "semantic_distant_high_weight"


static func set_grid_mode(stance: Dictionary, grid_mode: String) -> Dictionary:
	return NavStanceScript.with_updates(stance, {"grid_mode": grid_mode})


static func cycle_grid_mode(stance: Dictionary) -> Dictionary:
	var current: String = str(stance.get("grid_mode", NavStanceScript.GRID_CLOSURE_MAP))
	var modes: Array[String] = NavStanceScript.GRID_MODES
	var idx: int = modes.find(current)
	var next_idx: int = (idx + 1) % modes.size() if idx >= 0 else 0
	return set_grid_mode(stance, modes[next_idx])


static func closure_map_position(placement: Dictionary, z_scale: float) -> Vector3:
	## T → X, Y → Y, Z scale modulates depth (Z).
	var t_val: float = float(placement.get("t", 0.0))
	var y_val: float = float(placement.get("y", 0.0))
	var z_val: float = lerpf(0.5, 8.0, clampf(z_scale, 0.0, 1.0))
	return Vector3(t_val * 6.0, y_val * 4.0, z_val * 0.15)


static func closure_map_spread(closure_id: String, index: int) -> Vector3:
	## Deterministic separation so singulars never collapse onto one point when
	## T/Y metadata is empty or nearly identical. Kept compact so projected
	## Weight/Scale extremes stay inside the Overton frustum.
	var digest: int = absi(int(closure_id.hash()))
	var angle: float = float(index) * 2.399963 + float(digest % 360) * 0.0174533
	var radial: float = 0.72 + float(digest % 50) * 0.018 + float(index % 5) * 0.22
	var y_jitter: float = float((digest % 17) - 8) * 0.06 + float(index % 3) * 0.12
	var z_jitter: float = float((digest % 13) - 6) * 0.04
	return Vector3(cos(angle) * radial, y_jitter, sin(angle) * radial + z_jitter)


static func quarantine_rim_position(slot: int, total: int = 1) -> Vector3:
	## Outer quarantine shelf — clear of the synthesis cluster (SPAN_H≈2.7 + spread)
	## but still inside the default camera frustum. Stacked vertically on the +X rim.
	var count: int = maxi(total, 1)
	var t: float = float(slot) / float(maxi(count - 1, 1)) if count > 1 else 0.0
	var rim_x: float = 4.55 + float(slot % 2) * 0.35
	var rim_y: float = -0.55 + t * 2.6 + float(slot % 3) * 0.12
	var rim_z: float = 0.18 + float(slot % 2) * 0.08
	return Vector3(rim_x, rim_y, rim_z)


static func fallback_pattern_xyz(closure_id: String, index: int) -> Vector3:
	## Distinct from Closure Map layout: wider ring, elevated Y, forward Z bias.
	var digest: int = absi(int(closure_id.hash()))
	var angle: float = float(index) * 2.399963 + float(digest % 100) * 0.062
	var radius: float = 5.2 + float(index % 4) * 1.15 + float(digest % 20) * 0.05
	return Vector3(
		cos(angle) * radius,
		1.6 + sin(angle * 1.37) * 2.4 + float(digest % 7) * 0.12,
		sin(angle) * radius + 3.4
	)


static func pattern_space_position(xyz: Variant) -> Vector3:
	if typeof(xyz) == TYPE_VECTOR3:
		return xyz
	if typeof(xyz) == TYPE_DICTIONARY:
		return Vector3(
			float(xyz.get("x", 0.0)),
			float(xyz.get("y", 0.0)),
			float(xyz.get("z", 0.0))
		)
	if typeof(xyz) == TYPE_ARRAY and xyz.size() >= 3:
		return Vector3(float(xyz[0]), float(xyz[1]), float(xyz[2]))
	return Vector3.ZERO


static func morph_position(
	closure_map_pos: Vector3,
	pattern_xyz_pos: Vector3,
	grid_mode: String,
	morph_t: float = 0.0
) -> Vector3:
	var mode: String = String(grid_mode).strip_edges()
	if mode == NavStanceScript.GRID_PATTERN_SPACE_XYZ:
		return pattern_xyz_pos
	if mode == NavStanceScript.GRID_DUAL_TENSION:
		var blend: float = clampf(morph_t, 0.0, 1.0)
		return closure_map_pos.lerp(pattern_xyz_pos, blend)
	return closure_map_pos


static func displacement_vectors(nodes: Array, min_distance: float = 0.45) -> Array:
	## Per-node Closure Map → Pattern Space XYZ displacement (primary dual_tension signal).
	var out: Array = []
	for node_any in nodes:
		if typeof(node_any) != TYPE_DICTIONARY:
			continue
		var node: Dictionary = node_any
		var cm: Vector3 = node.get("closure_map_pos", Vector3.ZERO)
		var xyz: Vector3 = node.get("pattern_xyz_pos", Vector3.ZERO)
		if cm.distance_to(xyz) < min_distance:
			continue
		out.append({
			"kind": "cm_to_xyz",
			"from_id": str(node.get("closure_id", "")),
			"to_id": str(node.get("closure_id", "")),
			"from_pos": cm,
			"to_pos": xyz,
			"ghost_from": cm,
			"ghost_to": xyz,
		})
	return out


static func compute_tension_vectors(
	nodes: Array,
	embedding_similarity: Dictionary = {},
	similarity_close: float = 0.75,
	similarity_distant: float = 0.25,
	stance_distant: float = 3.5,
	high_weight: float = 0.8
) -> Array:
	## Pairwise semantic↔stance disagreement diagnostics (read-only UI state).
	## nodes: [{closure_id, closure_map_pos:Vector3, pattern_xyz_pos:Vector3,
	##          weight_magnitude:float, quadrant:String}]
	var tensions: Array = []
	for i in range(nodes.size()):
		if typeof(nodes[i]) != TYPE_DICTIONARY:
			continue
		var a: Dictionary = nodes[i]
		var a_id: String = str(a.get("closure_id", ""))
		var a_cm: Vector3 = a.get("closure_map_pos", Vector3.ZERO)
		var a_xyz: Vector3 = a.get("pattern_xyz_pos", Vector3.ZERO)
		var a_w: float = float(a.get("weight_magnitude", 0.0))
		for j in range(i + 1, nodes.size()):
			if typeof(nodes[j]) != TYPE_DICTIONARY:
				continue
			var b: Dictionary = nodes[j]
			var b_id: String = str(b.get("closure_id", ""))
			var b_cm: Vector3 = b.get("closure_map_pos", Vector3.ZERO)
			var b_xyz: Vector3 = b.get("pattern_xyz_pos", Vector3.ZERO)
			var b_w: float = float(b.get("weight_magnitude", 0.0))
			var sim: float = _pair_similarity(a_id, b_id, embedding_similarity, a_xyz, b_xyz)
			var stance_dist: float = a_cm.distance_to(b_cm)
			if sim >= similarity_close and stance_dist >= stance_distant:
				tensions.append({
					"kind": TENSION_SEMANTIC_CLOSE_STANCE_DISTANT,
					"from_id": a_id,
					"to_id": b_id,
					"from_pos": a_cm,
					"to_pos": b_cm,
					"ghost_from": a_xyz,
					"ghost_to": b_xyz,
					"similarity": sim,
					"stance_distance": stance_dist,
				})
			elif sim <= similarity_distant and a_w >= high_weight and b_w >= high_weight:
				tensions.append({
					"kind": TENSION_SEMANTIC_DISTANT_HIGH_WEIGHT,
					"from_id": a_id,
					"to_id": b_id,
					"from_pos": a_cm,
					"to_pos": b_cm,
					"ghost_from": a_xyz,
					"ghost_to": b_xyz,
					"similarity": sim,
					"stance_distance": stance_dist,
				})
	return tensions


static func _pair_similarity(
	a_id: String,
	b_id: String,
	embedding_similarity: Dictionary,
	a_xyz: Vector3,
	b_xyz: Vector3
) -> float:
	var key_ab: String = "%s|%s" % [a_id, b_id]
	var key_ba: String = "%s|%s" % [b_id, a_id]
	if embedding_similarity.has(key_ab):
		return clampf(float(embedding_similarity[key_ab]), 0.0, 1.0)
	if embedding_similarity.has(key_ba):
		return clampf(float(embedding_similarity[key_ba]), 0.0, 1.0)
	# Fallback: inverse normalised Euclidean in Pattern Space XYZ.
	var dist: float = a_xyz.distance_to(b_xyz)
	return clampf(1.0 - dist / 10.0, 0.0, 1.0)
