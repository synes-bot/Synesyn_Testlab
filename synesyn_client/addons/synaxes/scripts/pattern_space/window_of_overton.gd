@tool
extends RefCounted
## Movable Window of Overton HUD state (ADR-0037).
## Passive pan/scrub reveals Past/Future; committing relocation invokes Lever 4.

class_name WindowOfOverton

signal anchor_changed(anchor_id: String, provenance: Dictionary)
signal preview_changed(candidate_id: String)

const SCHEMA_REANCHOR := "stfx.reanchor.v1"


static func empty_hud() -> Dictionary:
	return {
		"anchor_id": "",
		"seed_fingerprint": "",
		"reanchor_depth": 0,
		"parent_content_hash": "",
		"parent_address": {"row_addr": [], "col_addr": []},
		"breadcrumb": [],
		"preview_candidate_id": "",
		"aperture_radius": 0.35,
		"relocating": false,
	}


static func build_reanchor_request(
	parent_closure_id: String,
	parent_content_hash: String,
	seed_spec: Dictionary,
	actor: Dictionary,
	parent_address: Dictionary = {}
) -> Dictionary:
	var cid: String = String(parent_closure_id).strip_edges()
	var chash: String = String(parent_content_hash).strip_edges()
	return {
		"parent_closure_id": cid,
		"parent_content_hash": chash,
		"parent_address": {
			"row_addr": parent_address.get("row_addr", []) if typeof(parent_address.get("row_addr", [])) == TYPE_ARRAY else [],
			"col_addr": parent_address.get("col_addr", []) if typeof(parent_address.get("col_addr", [])) == TYPE_ARRAY else [],
		},
		"seed_spec": seed_spec.duplicate(true),
		"reanchored_by": {
			"kind": str(actor.get("kind", "person")),
			"id": str(actor.get("id", "")),
			"label": str(actor.get("label", "")),
		},
	}


static func apply_reanchor_response(hud: Dictionary, response: Dictionary) -> Dictionary:
	## Fold Lever 4 response into HUD + breadcrumb without mutating history.
	var out: Dictionary = empty_hud()
	out.merge(hud, true)
	var provenance: Dictionary = response.get("reanchor_provenance", {}) if typeof(response.get("reanchor_provenance", {})) == TYPE_DICTIONARY else {}
	var parent_id: String = str(provenance.get("parent_closure_id", out.get("anchor_id", "")))
	var trail: Array = out.get("breadcrumb", []) if typeof(out.get("breadcrumb", [])) == TYPE_ARRAY else []
	if not parent_id.is_empty():
		var hop := {
			"closure_id": parent_id,
			"content_hash": str(provenance.get("parent_content_hash", "")),
			"seed_fingerprint": str(response.get("seed_fingerprint", provenance.get("seed_fingerprint", ""))),
		}
		trail = trail.duplicate()
		trail.append(hop)
	out["anchor_id"] = parent_id
	out["seed_fingerprint"] = str(response.get("seed_fingerprint", provenance.get("seed_fingerprint", "")))
	out["reanchor_depth"] = trail.size()
	out["parent_content_hash"] = str(provenance.get("parent_content_hash", ""))
	out["parent_address"] = provenance.get("parent_address", {"row_addr": [], "col_addr": []})
	out["breadcrumb"] = trail
	out["preview_candidate_id"] = ""
	out["relocating"] = false
	return out


static func set_preview(hud: Dictionary, candidate_id: String) -> Dictionary:
	var out: Dictionary = empty_hud()
	out.merge(hud, true)
	out["preview_candidate_id"] = String(candidate_id).strip_edges()
	out["relocating"] = not String(out["preview_candidate_id"]).is_empty()
	return out


static func cancel_preview(hud: Dictionary) -> Dictionary:
	var out: Dictionary = empty_hud()
	out.merge(hud, true)
	out["preview_candidate_id"] = ""
	out["relocating"] = false
	return out


static func is_safe_constellation(weight: Dictionary) -> bool:
	## ADR 0016 admissibility — never conflated with Time.
	var visual_state: String = str(weight.get("visual_state", ""))
	if visual_state == "hard_excluded":
		return false
	var provisional: Dictionary = weight.get("provisional", {}) if typeof(weight.get("provisional", {})) == TYPE_DICTIONARY else {}
	return bool(provisional.get("synthesis_eligible", true))


static func is_forbidden_nebula(weight: Dictionary) -> bool:
	return not is_safe_constellation(weight)
