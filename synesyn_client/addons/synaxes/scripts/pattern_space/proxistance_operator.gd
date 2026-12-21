@tool
extends RefCounted
## Cross-axis Proxistance verb over NavStance (ADR-0038).
## Four gestures: Dolly-Zoom, Oscillate, Recontextualise, Reframe Significance.
## Proxistance is never a third pole on Y.

class_name ProxistanceOperator

const NavStanceScript = preload(
	"res://addons/synaxes/scripts/pattern_space/nav_stance.gd"
)
const WindowOfOvertonScript = preload(
	"res://addons/synaxes/scripts/pattern_space/window_of_overton.gd"
)

const GESTURE_DOLLY_ZOOM := "dolly_zoom"
const GESTURE_OSCILLATE := "oscillate"
const GESTURE_RECONTEXTUALISE := "recontextualise"
const GESTURE_REFRAME := "reframe_significance"


static func dolly_zoom(stance: Dictionary, z_delta: float, weight_floor: float = -1.0) -> Dictionary:
	## Z + Weight: Singular ↔ Manifold while modulating visibility floor.
	var updates := {
		"z_scale": clampf(float(stance.get("z_scale", 0.55)) + z_delta, 0.0, 1.0),
	}
	if weight_floor >= 0.0:
		updates["weight_floor"] = clampf(weight_floor, 0.0, 1.0)
	return NavStanceScript.with_updates(stance, updates)


static func oscillate_start(stance: Dictionary, toward_deep: bool = true) -> Dictionary:
	## Y + Z: swing Distal ↔ Deep; stores restore snapshot under _proxistance_restore.
	var restore: Dictionary = NavStanceScript.clamp_stance(stance)
	var target_y: float = -0.85 if toward_deep else 0.85
	var target_z: float = clampf(float(stance.get("z_scale", 0.55)) - 0.15, 0.0, 1.0)
	var next: Dictionary = NavStanceScript.with_updates(stance, {
		"y_stratum": target_y,
		"z_scale": target_z,
	})
	next["_proxistance_restore"] = restore
	next["_proxistance_gesture"] = GESTURE_OSCILLATE
	return next


static func oscillate_release(stance: Dictionary) -> Dictionary:
	var restore: Variant = stance.get("_proxistance_restore", null)
	if typeof(restore) != TYPE_DICTIONARY:
		return NavStanceScript.clamp_stance(stance)
	var out: Dictionary = NavStanceScript.clamp_stance(restore)
	out.erase("_proxistance_restore")
	out.erase("_proxistance_gesture")
	return out


static func recontextualise_preview(stance: Dictionary, candidate_id: String) -> Dictionary:
	## T + Window of Overton preview — does not commit Lever 4 yet.
	return NavStanceScript.with_updates(stance, {
		"_recontextualise_candidate": String(candidate_id).strip_edges(),
		"_proxistance_gesture": GESTURE_RECONTEXTUALISE,
	})


static func recontextualise_commit_updates(
	stance: Dictionary,
	anchor_id: String,
	seed_fingerprint: String,
	reanchor_depth: int
) -> Dictionary:
	## After Lever 4 succeeds: relocate Now (T=0, Y=0) onto the new anchor.
	return NavStanceScript.with_updates(stance, {
		"t_offset": 0.0,
		"y_stratum": 0.0,
		"overton_anchor_id": String(anchor_id).strip_edges(),
		"seed_fingerprint": String(seed_fingerprint).strip_edges(),
		"reanchor_depth": maxi(0, reanchor_depth),
		"_recontextualise_candidate": "",
		"_proxistance_gesture": "",
	})


static func reframe_significance(stance: Dictionary, weight_floor: float) -> Dictionary:
	## Weight-only: pull peripheral toward Maximum visibility or release toward Minimum.
	return NavStanceScript.with_updates(stance, {
		"weight_floor": clampf(weight_floor, 0.0, 1.0),
		"_proxistance_gesture": GESTURE_REFRAME,
	})


static func active_gesture(stance: Dictionary) -> String:
	return str(stance.get("_proxistance_gesture", "")).strip_edges()


static func build_reanchor_from_stance(
	stance: Dictionary,
	parent_content_hash: String,
	seed_spec: Dictionary,
	actor: Dictionary,
	parent_address: Dictionary = {}
) -> Dictionary:
	var candidate: String = str(stance.get("_recontextualise_candidate", "")).strip_edges()
	if candidate.is_empty():
		candidate = str(stance.get("overton_anchor_id", "")).strip_edges()
	return WindowOfOvertonScript.build_reanchor_request(
		candidate,
		parent_content_hash,
		seed_spec,
		actor,
		parent_address
	)
