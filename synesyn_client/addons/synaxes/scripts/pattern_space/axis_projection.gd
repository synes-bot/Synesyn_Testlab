@tool
extends RefCounted
## Swappable four-axis projection pairs over NavStance (ADR-0038).
## Maps any unordered pair from {T, Y, Z, W} onto screen H/V without mutating stance.

class_name AxisProjection

const AXIS_T := "T"
const AXIS_Y := "Y"
const AXIS_Z := "Z"
const AXIS_W := "W"

const AXES: Array[String] = [AXIS_T, AXIS_Y, AXIS_Z, AXIS_W]

const PRESET_MULTIPLANE := "multiplane"
const PRESET_SIGNAL_SCALE := "signal_scale"
const PRESET_TRAJECTORY := "trajectory"

const POLE_LABELS: Dictionary = {
	AXIS_T: {"neg": "Past", "pos": "Future", "title": "Time"},
	AXIS_Y: {"neg": "Deep", "pos": "Distal", "title": "Depth"},
	AXIS_Z: {"neg": "Singular", "pos": "Manifold", "title": "Scale"},
	AXIS_W: {"neg": "Minimum", "pos": "Maximum", "title": "Weight"},
}

const PRESETS: Dictionary = {
	PRESET_MULTIPLANE: {"h": AXIS_T, "v": AXIS_Y, "label": "Multiplane (T×Y)"},
	PRESET_SIGNAL_SCALE: {"h": AXIS_W, "v": AXIS_Z, "label": "Signal × Scale (W×Z)"},
	PRESET_TRAJECTORY: {"h": AXIS_T, "v": AXIS_W, "label": "Trajectory (T×W)"},
}

# Keep planar extents inside the Overton sandbox frustum (fov≈55°, orbit≈6–12).
const SPAN_H := 2.7
const SPAN_V := 1.8
# Depth must stay shallow across all 6 pairs so spheres never recede into dots.
const SPAN_DEPTH := 0.55
const DEPTH_CLAMP := 0.42


static func normalize_pair(h_axis: String, v_axis: String) -> Dictionary:
	## Ensures H != V; if equal, auto-swaps V to the next axis in AXES.
	var h: String = _canon(h_axis)
	var v: String = _canon(v_axis)
	if h == v:
		var idx: int = AXES.find(h)
		v = AXES[(idx + 1) % AXES.size()]
	return {"h_axis": h, "v_axis": v, "swapped": _canon(h_axis) == _canon(v_axis)}


static func preset_pair(preset_id: String) -> Dictionary:
	var key: String = String(preset_id).strip_edges()
	if not PRESETS.has(key):
		key = PRESET_MULTIPLANE
	var preset: Dictionary = PRESETS[key]
	var pair: Dictionary = normalize_pair(str(preset.get("h", AXIS_T)), str(preset.get("v", AXIS_Y)))
	pair["preset"] = key
	pair["label"] = str(preset.get("label", key))
	return pair


static func all_unordered_pairs() -> Array:
	var pairs: Array = []
	for i in range(AXES.size()):
		for j in range(i + 1, AXES.size()):
			pairs.append(normalize_pair(AXES[i], AXES[j]))
	return pairs


static func pole_labels(h_axis: String, v_axis: String) -> Dictionary:
	var pair: Dictionary = normalize_pair(h_axis, v_axis)
	var h: String = str(pair.get("h_axis", AXIS_T))
	var v: String = str(pair.get("v_axis", AXIS_Y))
	var h_poles: Dictionary = POLE_LABELS.get(h, {})
	var v_poles: Dictionary = POLE_LABELS.get(v, {})
	return {
		"h_axis": h,
		"v_axis": v,
		"h_title": str(h_poles.get("title", h)),
		"v_title": str(v_poles.get("title", v)),
		"h_left": str(h_poles.get("neg", "")),
		"h_right": str(h_poles.get("pos", "")),
		"v_bottom": str(v_poles.get("neg", "")),
		"v_top": str(v_poles.get("pos", "")),
		"h_band": "H: %s ↔ %s" % [str(h_poles.get("neg", "")), str(h_poles.get("pos", ""))],
		"v_band": "V: %s ↔ %s" % [str(v_poles.get("neg", "")), str(v_poles.get("pos", ""))],
	}


static func remaining_axes(h_axis: String, v_axis: String) -> Array:
	var pair: Dictionary = normalize_pair(h_axis, v_axis)
	var used: Dictionary = {
		str(pair.get("h_axis", "")): true,
		str(pair.get("v_axis", "")): true,
	}
	var rem: Array = []
	for axis_id in AXES:
		if not used.has(axis_id):
			rem.append(axis_id)
	return rem


static func axis_scalar(axis_id: String, values: Dictionary) -> float:
	## Returns normalised scalar in [-1, +1] for planar mapping.
	match _canon(axis_id):
		AXIS_T:
			return clampf(float(values.get("t", 0.0)), -1.0, 1.0)
		AXIS_Y:
			return clampf(float(values.get("y", 0.0)), -1.0, 1.0)
		AXIS_Z:
			# Singular (0) → -1, Manifold (1) → +1
			return clampf(float(values.get("z", 0.55)) * 2.0 - 1.0, -1.0, 1.0)
		AXIS_W:
			# Minimum (0) → -1, Maximum (1) → +1
			return clampf(float(values.get("w", 0.5)) * 2.0 - 1.0, -1.0, 1.0)
		_:
			return 0.0


static func project(
	values: Dictionary,
	h_axis: String,
	v_axis: String,
	spread: Vector3 = Vector3.ZERO
) -> Dictionary:
	## Project stance scalars onto H/V plane; remaining axes → depth + mass.
	var pair: Dictionary = normalize_pair(h_axis, v_axis)
	var h: String = str(pair.get("h_axis", AXIS_T))
	var v: String = str(pair.get("v_axis", AXIS_Y))
	var rem: Array = remaining_axes(h, v)
	var depth_axis: String = str(rem[0]) if rem.size() > 0 else AXIS_Z
	var mass_axis: String = str(rem[1]) if rem.size() > 1 else AXIS_W
	var h_s: float = axis_scalar(h, values)
	var v_s: float = axis_scalar(v, values)
	var d_s: float = axis_scalar(depth_axis, values)
	var m_s: float = axis_scalar(mass_axis, values)
	var depth_z: float = clampf(d_s * SPAN_DEPTH * 0.22, -DEPTH_CLAMP, DEPTH_CLAMP)
	# Soften spread on depth so jitter never pushes spheres out of the frustum.
	var spread_safe := Vector3(spread.x, spread.y, clampf(spread.z * 0.35, -0.2, 0.2))
	var pos := Vector3(h_s * SPAN_H, v_s * SPAN_V, depth_z) + spread_safe
	var poles: Dictionary = pole_labels(h, v)
	var result := {
		"position": pos,
		"h_axis": h,
		"v_axis": v,
		"h_value": h_s,
		"v_value": v_s,
		"depth_axis": depth_axis,
		"depth_value": d_s,
		"depth_z": depth_z,
		"mass_axis": mass_axis,
		"mass_value": clampf((m_s + 1.0) * 0.5, 0.0, 1.0),
		"poles": poles,
		"swapped": bool(pair.get("swapped", false)),
	}
	# Weight override Δ ghost whenever W is on the planar pair (W×Z or T×W).
	if (h == AXIS_W or v == AXIS_W) and values.has("w_provisional"):
		var w_prov: float = clampf(float(values.get("w_provisional", 0.5)) * 2.0 - 1.0, -1.0, 1.0)
		var w_eff: float = axis_scalar(AXIS_W, values)
		var delta: float = float(values.get("override_delta", w_eff - w_prov))
		var mag_diff: float = absf(float(values.get("w", 0.5)) - float(values.get("w_provisional", 0.5)))
		var has_override: bool = bool(values.get("has_human_override", false))
		var show_delta: bool = absf(delta) > 0.01 or mag_diff > 0.01 or (has_override and mag_diff > 0.005)
		result["provisional_w"] = w_prov
		result["override_delta"] = delta
		result["show_weight_delta"] = show_delta
		var prov_pos := Vector3(h_s * SPAN_H, v_s * SPAN_V, depth_z) + spread_safe
		if h == AXIS_W:
			prov_pos.x = w_prov * SPAN_H + spread_safe.x
		if v == AXIS_W:
			prov_pos.y = w_prov * SPAN_V + spread_safe.y
		result["provisional_position"] = prov_pos
	else:
		result["show_weight_delta"] = false
	return result


static func values_from_stance_weight(
	stance: Dictionary,
	weight: Dictionary,
	placement: Dictionary = {}
) -> Dictionary:
	var effective: Dictionary = weight.get("effective", {}) if typeof(weight.get("effective", {})) == TYPE_DICTIONARY else {}
	var provisional: Dictionary = weight.get("provisional", {}) if typeof(weight.get("provisional", {})) == TYPE_DICTIONARY else {}
	var t_val: float = float(placement.get("t", stance.get("t_offset", 0.0)))
	var y_val: float = float(placement.get("y", stance.get("y_stratum", 0.0)))
	# Prefer placement T/Y (closure-local); fall back to stance scrub offsets.
	if placement.is_empty():
		t_val = float(stance.get("t_offset", 0.0))
		y_val = float(stance.get("y_stratum", 0.0))
	else:
		# Combine closure placement with observer scrub so scrubbing still pans.
		t_val = clampf(float(placement.get("t", 0.0)) - float(stance.get("t_offset", 0.0)), -1.0, 1.0)
		y_val = clampf(float(placement.get("y", 0.0)), -1.0, 1.0)
	return {
		"t": t_val,
		"y": y_val,
		"z": float(stance.get("z_scale", 0.55)),
		"w": float(effective.get("magnitude", provisional.get("magnitude", 0.5))),
		"w_provisional": float(provisional.get("magnitude", 0.5)),
		"override_delta": float(effective.get("override_delta", 0.0)),
		"has_human_override": bool(effective.get("has_human_override", false)),
	}


static func _canon(axis_id: String) -> String:
	var a: String = String(axis_id).strip_edges().to_upper()
	if a == "WEIGHT":
		return AXIS_W
	if AXES.has(a):
		return a
	return AXIS_T
