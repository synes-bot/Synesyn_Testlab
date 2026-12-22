@tool
extends RefCounted
## Throwaway prototype for the revised 6-mechanic SynAxes navigation & sensemaking plan
## (mass-sensitive camera pull CUT; ambient thread thrumming CUT):
## (1) Directional axis-encoded snap transitions on projection switches (0.000 residual drift)
## (2) Provenance brightening on hover & delta-only thrumming (uncommitted edits / broken chain only)
## (3) Non-coercive epistemic checkpointing (explored_region, attributed_closure, committed_edit)
## (4) Two-closure comparison pin (side-by-side M, P/A/R, Δ, sources/provenance)
## (5) Rewindable navigation & edit breadcrumb trail
## (6) Cross-session memory (past-session vs current-session attribution + projection/pin restore)

class_name GameNavPrototype

const AxisProjectionScript = preload(
	"res://addons/synaxes/scripts/pattern_space/axis_projection.gd"
)
const SandboxEdgeThreadsScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_edge_threads.gd"
)

# Mechanic 1: Directional snap constants
const SNAP_NODE_IMPULSE_AMP := 1.35
const SNAP_CAMERA_IMPULSE_AMP := 0.45

# Mechanic 2: Hover brightening & delta-only thrum constants
const HOVER_BRIGHTNESS_COMPLETE := 1.35
const HOVER_BRIGHTNESS_DEFAULT := 1.0
const THRUM_FREQ_HZ := 3.2
const THRUM_AMP_UNCOMMITTED := 0.28
const THRUM_AMP_BROKEN_PROVENANCE := 0.36

# Mechanic 3: Epistemic checkpoint kinds (strictly non-coercive)
const CP_EXPLORED_REGION := "explored_region"
const CP_ATTRIBUTED_CLOSURE := "attributed_closure"
const CP_COMMITTED_EDIT := "committed_edit"

# Mechanic 6: Default session memory path
const DEFAULT_SESSION_MEMORY_PATH := "user://synaxes_session_memory.json"

var directional_snap_enabled: bool = true

# (1) Directional snap state
var _snap_axis_dir: Vector3 = Vector3.ZERO
var _snap_dominant_axis: String = "NONE"
var _snap_changed_axes: Array[String] = []
var _snap_from_pair: String = ""
var _snap_to_pair: String = ""

# (2) Hover brightening & delta-only thrum state
var _hovered_closure_id: String = ""
var _pending_edit_deltas: Dictionary = {} # closure_id -> float (abs delta from committed/effective)
var _thrum_phase: float = 0.0

# (3) Epistemic checkpoints
var _checkpoints: Array = []

# (4) Two-closure comparison pins (max 2)
var _pinned_ids: Array[String] = []

# (5) Rewindable breadcrumb trail
var _breadcrumbs: Array = []

# (6) Cross-session memory
var _past_session_attributions: Dictionary = {} # closure_id -> Dictionary
var _current_session_attributions: Dictionary = {} # closure_id -> Dictionary


# ============================================================================
# (1) Directional Axis-Encoded Snap Transitions
# ============================================================================

func begin_projection_snap(
	old_h: String,
	old_v: String,
	new_h: String,
	new_v: String
) -> Dictionary:
	_snap_from_pair = "%s×%s" % [old_h, old_v]
	_snap_to_pair = "%s×%s" % [new_h, new_v]
	_snap_changed_axes.clear()

	var h_changed: bool = old_h != new_h
	var v_changed: bool = old_v != new_v
	if h_changed:
		_snap_changed_axes.append(new_h)
	if v_changed:
		_snap_changed_axes.append(new_v)

	var dir: Vector3 = Vector3.ZERO
	if not h_changed and not v_changed:
		dir = Vector3.ZERO
	elif not h_changed and v_changed:
		dir = _axis_signature_vector(new_v, false)
	elif h_changed and not v_changed:
		dir = _axis_signature_vector(new_h, true)
	else:
		var v_sig: Vector3 = _axis_signature_vector(new_v, false)
		var h_sig: Vector3 = _axis_signature_vector(new_h, true)
		if new_v == AxisProjectionScript.AXIS_Z or new_h == AxisProjectionScript.AXIS_Z:
			dir = (Vector3(0.0, 0.0, 1.0) * 0.96 + h_sig * 0.28).normalized()
		elif new_v == AxisProjectionScript.AXIS_Y or new_h == AxisProjectionScript.AXIS_Y:
			dir = (Vector3(0.0, 1.0, 0.0) * 0.96 + h_sig * 0.28).normalized()
		else:
			dir = (h_sig * 0.8 + v_sig * 0.6).normalized()

	_snap_axis_dir = dir
	_snap_dominant_axis = _dominant_axis_name(dir)
	return get_snap_state()


func get_snap_state() -> Dictionary:
	return {
		"enabled": directional_snap_enabled,
		"from_pair": _snap_from_pair,
		"to_pair": _snap_to_pair,
		"changed_axes": _snap_changed_axes.duplicate(),
		"snap_axis_dir": _snap_axis_dir,
		"dominant_axis": _snap_dominant_axis,
	}


func sample_snap_node_position(
	from_pos: Vector3,
	to_pos: Vector3,
	raw_t: float
) -> Vector3:
	var t: float = clampf(raw_t, 0.0, 1.0)
	if t >= 1.0:
		return to_pos
	if not directional_snap_enabled:
		var eased: float = 1.0 - pow(1.0 - t, 3.0)
		return from_pos.lerp(to_pos, eased)
	var snap_t: float = 1.0 - pow(1.0 - t, 4.0)
	var env: float = sin(PI * t) * (1.0 - t)
	return from_pos.lerp(to_pos, snap_t) + _snap_axis_dir * (SNAP_NODE_IMPULSE_AMP * env)


func sample_snap_camera_offset(raw_t: float) -> Vector3:
	var t: float = clampf(raw_t, 0.0, 1.0)
	if not directional_snap_enabled or t <= 0.0 or t >= 1.0:
		return Vector3.ZERO
	var env: float = sin(PI * t) * (1.0 - t)
	return _snap_axis_dir * (SNAP_CAMERA_IMPULSE_AMP * env)


static func _axis_signature_vector(axis_id: String, is_horizontal_slot: bool) -> Vector3:
	match String(axis_id).strip_edges().to_upper():
		AxisProjectionScript.AXIS_Y:
			return Vector3(0.0, 1.0, 0.0)
		AxisProjectionScript.AXIS_Z:
			return Vector3(0.0, 0.0, 1.0)
		AxisProjectionScript.AXIS_T:
			return Vector3(1.0, 0.0, 0.0)
		AxisProjectionScript.AXIS_W:
			return Vector3(1.0, 0.0, 0.0) if is_horizontal_slot else Vector3(0.0, 1.0, 0.0)
		_:
			return Vector3(1.0, 0.0, 0.0)


static func _dominant_axis_name(v: Vector3) -> String:
	var ax: float = absf(v.x)
	var ay: float = absf(v.y)
	var az: float = absf(v.z)
	if ax < 0.001 and ay < 0.001 and az < 0.001:
		return "NONE"
	if az >= ax and az >= ay:
		return "Z"
	if ay >= ax and ay >= az:
		return "Y"
	return "X"


# ============================================================================
# (2) Provenance Brightening on Hover & Delta-Only Thrumming
# ============================================================================

func tick_thrum(delta: float) -> void:
	_thrum_phase = fmod(_thrum_phase + maxf(delta, 0.0) * TAU * THRUM_FREQ_HZ, TAU)


func set_hovered_closure(closure_id: String) -> void:
	_hovered_closure_id = String(closure_id).strip_edges()


func get_hovered_closure() -> String:
	return _hovered_closure_id


func set_pending_edit_delta(closure_id: String, delta_value: float) -> void:
	var cid: String = String(closure_id).strip_edges()
	if cid.is_empty():
		return
	if absf(delta_value) <= 0.0005:
		_pending_edit_deltas.erase(cid)
	else:
		_pending_edit_deltas[cid] = delta_value


func clear_pending_edit_delta(closure_id: String) -> void:
	_pending_edit_deltas.erase(String(closure_id).strip_edges())


func evaluate_closure_feedback(closure_id: String, signals: Dictionary) -> Dictionary:
	var cid: String = String(closure_id).strip_edges()
	var prov: Dictionary = signals.get("provenance_signals", {}) if typeof(signals.get("provenance_signals", {})) == TYPE_DICTIONARY else {}
	var rel: Dictionary = signals.get("relational_signals", {}) if typeof(signals.get("relational_signals", {})) == TYPE_DICTIONARY else {}
	var chain_complete: bool = bool(prov.get("chain_complete", false))
	var is_hovered: bool = (not cid.is_empty()) and cid == _hovered_closure_id
	var brightened: bool = is_hovered and chain_complete
	var brightness: float = HOVER_BRIGHTNESS_COMPLETE if brightened else HOVER_BRIGHTNESS_DEFAULT
	var brightened_peers: Array = SandboxEdgeThreadsScript.closure_peer_ids(rel) if brightened else []

	var pending_delta: float = float(_pending_edit_deltas.get(cid, 0.0))
	var has_uncommitted: bool = absf(pending_delta) > 0.0005
	var broken_provenance: bool = not chain_complete

	# Delta-only thrumming: NEVER ambient. Only flags uncommitted edits or broken provenance.
	var thrum_reason: String = "none"
	var thrum_amp: float = 0.0
	if broken_provenance:
		thrum_reason = "broken_provenance"
		thrum_amp = THRUM_AMP_BROKEN_PROVENANCE
	elif has_uncommitted:
		thrum_reason = "uncommitted_edit"
		thrum_amp = THRUM_AMP_UNCOMMITTED

	var thrum_active: bool = thrum_amp > 0.0
	var thrum_signal: float = thrum_amp * (0.5 + 0.5 * sin(_thrum_phase)) if thrum_active else 0.0

	return {
		"closure_id": cid,
		"hovered": is_hovered,
		"chain_complete": chain_complete,
		"brightened": brightened,
		"brightness_multiplier": brightness,
		"brightened_peer_ids": brightened_peers,
		"thrum_active": thrum_active,
		"thrum_reason": thrum_reason,
		"thrum_amplitude": thrum_amp,
		"thrum_signal": thrum_signal,
		"ambient_thrum": false,
		"pending_edit_delta": pending_delta,
	}


# ============================================================================
# (3) Non-Coercive Epistemic Checkpointing
# ============================================================================

func record_checkpoint(kind: String, summary: String, meta: Dictionary = {}) -> Dictionary:
	var valid_kinds: Array[String] = [CP_EXPLORED_REGION, CP_ATTRIBUTED_CLOSURE, CP_COMMITTED_EDIT]
	var clean_kind: String = kind if valid_kinds.has(kind) else CP_EXPLORED_REGION
	var entry := {
		"index": _checkpoints.size(),
		"kind": clean_kind,
		"summary": summary,
		"meta": meta.duplicate(true),
		"recorded_at_unix": Time.get_unix_time_from_system(),
	}
	_checkpoints.append(entry)
	return entry


func get_epistemic_checkpoints() -> Dictionary:
	var counts := {
		CP_EXPLORED_REGION: 0,
		CP_ATTRIBUTED_CLOSURE: 0,
		CP_COMMITTED_EDIT: 0,
	}
	for cp_any in _checkpoints:
		var k: String = str(cp_any.get("kind", ""))
		if counts.has(k):
			counts[k] = int(counts[k]) + 1
	return {
		"total": _checkpoints.size(),
		"counts": counts,
		"entries": _checkpoints.duplicate(true),
		"coercive_nudges": 0,
		"pressure_prompts": [],
	}


# ============================================================================
# (4) Two-Closure Comparison Pin
# ============================================================================

func pin_closure(closure_id: String) -> Array[String]:
	var cid: String = String(closure_id).strip_edges()
	if cid.is_empty():
		return _pinned_ids.duplicate()
	if _pinned_ids.has(cid):
		return _pinned_ids.duplicate()
	if _pinned_ids.size() >= 2:
		_pinned_ids.remove_at(0)
	_pinned_ids.append(cid)
	return _pinned_ids.duplicate()


func unpin_closure(closure_id: String) -> Array[String]:
	var cid: String = String(closure_id).strip_edges()
	_pinned_ids.erase(cid)
	return _pinned_ids.duplicate()


func clear_pins() -> void:
	_pinned_ids.clear()


func get_pinned_ids() -> Array[String]:
	return _pinned_ids.duplicate()


func build_comparison_payload(
	weights_by_id: Dictionary,
	signals_by_id: Dictionary
) -> Dictionary:
	if _pinned_ids.size() < 2:
		return {
			"ready": false,
			"pinned_ids": _pinned_ids.duplicate(),
			"left": {},
			"right": {},
			"deltas": {},
			"provenance_comparison": {},
		}
	var id_a: String = _pinned_ids[0]
	var id_b: String = _pinned_ids[1]
	var side_a: Dictionary = _closure_compare_side(
		id_a,
		weights_by_id.get(id_a, {}),
		signals_by_id.get(id_a, {})
	)
	var side_b: Dictionary = _closure_compare_side(
		id_b,
		weights_by_id.get(id_b, {}),
		signals_by_id.get(id_b, {})
	)

	var srcs_a: Array = side_a.get("resolved_source_ids", [])
	var srcs_b: Array = side_b.get("resolved_source_ids", [])
	var shared: Array = []
	var only_a: Array = []
	var only_b: Array = []
	for s in srcs_a:
		if srcs_b.has(s):
			shared.append(s)
		else:
			only_a.append(s)
	for s in srcs_b:
		if not srcs_a.has(s):
			only_b.append(s)

	var peers_a: Array = SandboxEdgeThreadsScript.closure_peer_ids(
		signals_by_id.get(id_a, {}).get("relational_signals", {})
	)
	var peers_b: Array = SandboxEdgeThreadsScript.closure_peer_ids(
		signals_by_id.get(id_b, {}).get("relational_signals", {})
	)
	var direct_rel: bool = peers_a.has(id_b) or peers_b.has(id_a)

	return {
		"ready": true,
		"pinned_ids": [id_a, id_b],
		"left": side_a,
		"right": side_b,
		"deltas": {
			"delta_m": float(side_b["effective_m"]) - float(side_a["effective_m"]),
			"delta_provisional_m": float(side_b["provisional_m"]) - float(side_a["provisional_m"]),
			"delta_p": float(side_b["p"]) - float(side_a["p"]),
			"delta_a": float(side_b["a"]) - float(side_a["a"]),
			"delta_r": float(side_b["r"]) - float(side_a["r"]),
		},
		"provenance_comparison": {
			"both_chain_complete": bool(side_a["chain_complete"]) and bool(side_b["chain_complete"]),
			"shared_sources": shared,
			"unique_sources_left": only_a,
			"unique_sources_right": only_b,
			"direct_relation": direct_rel,
		},
	}


static func _closure_compare_side(
	closure_id: String,
	weight: Dictionary,
	signals: Dictionary
) -> Dictionary:
	var prov_w: Dictionary = weight.get("provisional", {}) if typeof(weight.get("provisional", {})) == TYPE_DICTIONARY else {}
	var eff_w: Dictionary = weight.get("effective", {}) if typeof(weight.get("effective", {})) == TYPE_DICTIONARY else {}
	var comps: Dictionary = prov_w.get("components", {}) if typeof(prov_w.get("components", {})) == TYPE_DICTIONARY else {}
	var prov_s: Dictionary = signals.get("provenance_signals", {}) if typeof(signals.get("provenance_signals", {})) == TYPE_DICTIONARY else {}
	return {
		"closure_id": closure_id,
		"effective_m": float(eff_w.get("magnitude", 0.0)),
		"provisional_m": float(prov_w.get("magnitude", 0.0)),
		"override_delta": float(eff_w.get("override_delta", 0.0)),
		"has_human_override": bool(eff_w.get("has_human_override", false)),
		"p": float(comps.get("provenance", 0.0)),
		"a": float(comps.get("admissibility", 0.0)),
		"r": float(comps.get("relational", 0.0)),
		"chain_complete": bool(prov_s.get("chain_complete", false)),
		"resolved_source_ids": (prov_s.get("resolved_source_ids", []) as Array).duplicate(),
		"missing_source_ids": (prov_s.get("missing_source_ids", []) as Array).duplicate(),
	}


# ============================================================================
# (5) Rewindable Navigation & Edit Breadcrumb Trail
# ============================================================================

func push_breadcrumb(kind: String, label: String, snapshot: Dictionary) -> Dictionary:
	var entry := {
		"index": _breadcrumbs.size(),
		"kind": kind,
		"label": label,
		"snapshot": snapshot.duplicate(true),
		"recorded_at_unix": Time.get_unix_time_from_system(),
	}
	_breadcrumbs.append(entry)
	return entry


func get_breadcrumbs() -> Array:
	return _breadcrumbs.duplicate(true)


func get_breadcrumb(index: int) -> Dictionary:
	if index < 0 or index >= _breadcrumbs.size():
		return {}
	return (_breadcrumbs[index] as Dictionary).duplicate(true)


func truncate_breadcrumbs_after(index: int) -> void:
	if index < 0:
		_breadcrumbs.clear()
		return
	if index + 1 < _breadcrumbs.size():
		_breadcrumbs.resize(index + 1)


# ============================================================================
# (6) Cross-Session Memory
# ============================================================================

func mark_current_session_attribution(
	closure_id: String,
	effective_magnitude: float,
	rationale: String,
	ascription_id: String = ""
) -> void:
	var cid: String = String(closure_id).strip_edges()
	if cid.is_empty():
		return
	_current_session_attributions[cid] = {
		"closure_id": cid,
		"effective_magnitude": effective_magnitude,
		"rationale": rationale,
		"ascription_id": ascription_id,
		"origin": "current_session",
		"saved_at_unix": Time.get_unix_time_from_system(),
	}


func get_attribution_origin(closure_id: String) -> String:
	var cid: String = String(closure_id).strip_edges()
	var in_past: bool = _past_session_attributions.has(cid)
	var in_curr: bool = _current_session_attributions.has(cid)
	if in_past and in_curr:
		return "both"
	if in_curr:
		return "current_session"
	if in_past:
		return "past_session"
	return "none"


func get_session_memory_summary() -> Dictionary:
	return {
		"past_session_ids": _past_session_attributions.keys(),
		"current_session_ids": _current_session_attributions.keys(),
		"past_session_attributions": _past_session_attributions.duplicate(true),
		"current_session_attributions": _current_session_attributions.duplicate(true),
	}


func save_session_memory(
	projection: Dictionary,
	path: String = DEFAULT_SESSION_MEMORY_PATH
) -> Dictionary:
	var merged_past: Dictionary = _past_session_attributions.duplicate(true)
	for cid_any in _current_session_attributions.keys():
		var cid: String = String(cid_any)
		var rec: Dictionary = (_current_session_attributions[cid] as Dictionary).duplicate(true)
		rec["origin"] = "past_session"
		merged_past[cid] = rec
	var payload := {
		"schema": "synaxes.session_memory.v1",
		"saved_at_unix": Time.get_unix_time_from_system(),
		"last_projection": {
			"h_axis": str(projection.get("h_axis", AxisProjectionScript.AXIS_T)),
			"v_axis": str(projection.get("v_axis", AxisProjectionScript.AXIS_Y)),
			"preset": str(projection.get("preset", AxisProjectionScript.PRESET_MULTIPLANE)),
		},
		"pinned_closure_ids": _pinned_ids.duplicate(),
		"past_session_attributions": merged_past,
	}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "error": "cannot_open_write", "path": path}
	file.store_string(JSON.stringify(payload, "	"))
	file.close()
	return {"ok": true, "path": path, "payload": payload}


func load_session_memory(path: String = DEFAULT_SESSION_MEMORY_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "not_found", "path": path}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "cannot_open_read", "path": path}
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "error": "invalid_json", "path": path}
	var data: Dictionary = parsed
	_past_session_attributions.clear()
	var past_any: Variant = data.get("past_session_attributions", {})
	if typeof(past_any) == TYPE_DICTIONARY:
		for cid_any in (past_any as Dictionary).keys():
			var cid: String = String(cid_any)
			var rec: Dictionary = ((past_any as Dictionary)[cid] as Dictionary).duplicate(true)
			rec["origin"] = "past_session"
			_past_session_attributions[cid] = rec
	_pinned_ids.clear()
	var pins_any: Variant = data.get("pinned_closure_ids", [])
	if typeof(pins_any) == TYPE_ARRAY:
		for p_any in pins_any:
			pin_closure(str(p_any))
	return {
		"ok": true,
		"path": path,
		"last_projection": data.get("last_projection", {}),
		"pinned_closure_ids": _pinned_ids.duplicate(),
		"past_session_count": _past_session_attributions.size(),
	}
