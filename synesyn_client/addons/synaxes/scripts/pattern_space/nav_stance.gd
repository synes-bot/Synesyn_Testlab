@tool
extends RefCounted
## Immutable-style NavStance for four-axis Closure Map navigation (ADR-0037/0038).
## Owned entirely by SynAxes — never pushed into stfx_core.

class_name NavStance

const GRID_CLOSURE_MAP := "closure_map"
const GRID_PATTERN_SPACE_XYZ := "pattern_space_xyz"
const GRID_DUAL_TENSION := "dual_tension"

const GRID_MODES: Array[String] = [
	GRID_CLOSURE_MAP,
	GRID_PATTERN_SPACE_XYZ,
	GRID_DUAL_TENSION,
]


static func default_stance() -> Dictionary:
	return {
		"t_offset": 0.0,
		"y_stratum": 0.0,
		"z_scale": 0.55,
		"weight_floor": 0.0,
		"overton_anchor_id": "",
		"grid_mode": GRID_CLOSURE_MAP,
		"audit_lens": false,
		"reanchor_depth": 0,
		"seed_fingerprint": "",
	}


static func clamp_stance(stance: Dictionary) -> Dictionary:
	var out: Dictionary = default_stance()
	out.merge(stance, true)
	out["t_offset"] = clampf(float(out.get("t_offset", 0.0)), -1.0, 1.0)
	out["y_stratum"] = clampf(float(out.get("y_stratum", 0.0)), -1.0, 1.0)
	out["z_scale"] = clampf(float(out.get("z_scale", 0.55)), 0.0, 1.0)
	out["weight_floor"] = clampf(float(out.get("weight_floor", 0.0)), 0.0, 1.0)
	out["overton_anchor_id"] = String(out.get("overton_anchor_id", "")).strip_edges()
	var grid_mode: String = String(out.get("grid_mode", GRID_CLOSURE_MAP)).strip_edges()
	if not GRID_MODES.has(grid_mode):
		grid_mode = GRID_CLOSURE_MAP
	out["grid_mode"] = grid_mode
	out["audit_lens"] = bool(out.get("audit_lens", false))
	out["reanchor_depth"] = maxi(0, int(out.get("reanchor_depth", 0)))
	out["seed_fingerprint"] = String(out.get("seed_fingerprint", "")).strip_edges()
	return out


static func with_updates(stance: Dictionary, updates: Dictionary) -> Dictionary:
	var merged: Dictionary = clamp_stance(stance)
	merged.merge(updates, true)
	return clamp_stance(merged)


static func t_pole_label(t_offset: float) -> String:
	if t_offset < -0.02:
		return "Past"
	if t_offset > 0.02:
		return "Future"
	return "Now"


static func y_pole_label(y_stratum: float) -> String:
	if y_stratum < -0.02:
		return "Deep"
	if y_stratum > 0.02:
		return "Distal"
	return "Horizon"
