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


static func compute_tension_vectors(
	nodes: Array,
	embedding_similarity: Dictionary = {},
	similarity_close: float = 0.75,
	similarity_distant: float = 0.25,
	stance_distant: float = 3.5,
	high_weight: float = 0.8
) -> Array:
	## Ghosted displacement / tension diagnostics (read-only UI state).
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
