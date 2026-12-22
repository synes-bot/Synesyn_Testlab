extends RefCounted
## Human ascription actions (override / quarantine / release / revert) for the
## Weight Axis sandbox. Static helpers operating on the sandbox host node so the
## host keeps its public signals, handlers and test hooks unchanged. Also hosts
## breadcrumb rewind, which restores pre-edit ascriptions.

const WeightVectorEngineScript = preload(
	"res://addons/synaxes/scripts/pattern_space/weight_vector_engine.gd"
)
const NavStanceScript = preload(
	"res://addons/synaxes/scripts/pattern_space/nav_stance.gd"
)
const GameNavPrototypeScript = preload(
	"res://addons/synaxes/scripts/pattern_space/game_nav_prototype.gd"
)


static func override_pressed(host: Node) -> void:
	if host._selected_closure_id.is_empty():
		return
	var weight: Dictionary = host.get_weight(host._selected_closure_id)
	if weight.is_empty():
		return
	if not bool(weight.get("can_override", false)):
		var reason: String = "Hard ADR 0016 exclusion blocks weight override."
		host.override_rejected.emit(host._selected_closure_id, reason)
		if host._status_label:
			host._status_label.text = reason
		return
	var rationale: String = String(host._rationale_edit.text).strip_edges() if host._rationale_edit else ""
	if rationale.is_empty():
		if host._status_label:
			host._status_label.text = "Rationale is required for human ascription."
		return
	var provisional: Dictionary = weight.get("provisional", {}) if typeof(weight.get("provisional", {})) == TYPE_DICTIONARY else {}
	var magnitude: float = float(host._magnitude_slider.value) if host._magnitude_slider else float(provisional.get("magnitude", 0.0))
	var payload: Dictionary = WeightVectorEngineScript.build_override_payload(
		magnitude, provisional, WeightVectorEngineScript.MODE_HUMAN_OVERRIDE
	)
	await commit_ascription(
		host,
		host._selected_closure_id,
		WeightVectorEngineScript.KIND_WEIGHT_OVERRIDE,
		payload,
		rationale
	)

static func quarantine_pressed(host: Node) -> void:
	if host._selected_closure_id.is_empty():
		return
	var weight: Dictionary = host.get_weight(host._selected_closure_id)
	if not bool(weight.get("can_quarantine", false)):
		if host._status_label:
			host._status_label.text = "Only admissible closures can be manually quarantined."
		return
	var rationale: String = String(host._rationale_edit.text).strip_edges() if host._rationale_edit else ""
	if rationale.is_empty():
		if host._status_label:
			host._status_label.text = "Rationale is required to quarantine."
		return
	await commit_ascription(
		host,
		host._selected_closure_id,
		WeightVectorEngineScript.KIND_QUARANTINE,
		WeightVectorEngineScript.build_quarantine_payload(WeightVectorEngineScript.MODE_HUMAN_QUARANTINE),
		rationale
	)


static func release_quarantine_pressed(host: Node) -> void:
	if host._selected_closure_id.is_empty():
		return
	var weight: Dictionary = host.get_weight(host._selected_closure_id)
	if not bool(weight.get("can_release_quarantine", false)):
		if host._status_label:
			host._status_label.text = "Only human-quarantined closures can be restored."
		return
	var rationale: String = String(host._rationale_edit.text).strip_edges() if host._rationale_edit else ""
	if rationale.is_empty():
		rationale = "Restore from human quarantine."
	await commit_ascription(
		host,
		host._selected_closure_id,
		WeightVectorEngineScript.KIND_QUARANTINE,
		WeightVectorEngineScript.build_quarantine_payload(WeightVectorEngineScript.MODE_RELEASE_QUARANTINE),
		rationale
	)


static func revert_pressed(host: Node) -> void:
	if host._selected_closure_id.is_empty():
		return
	var weight: Dictionary = host.get_weight(host._selected_closure_id)
	if weight.is_empty() or not bool(weight.get("can_override", false)):
		return
	var provisional: Dictionary = weight.get("provisional", {}) if typeof(weight.get("provisional", {})) == TYPE_DICTIONARY else {}
	var payload: Dictionary = WeightVectorEngineScript.build_override_payload(
		float(provisional.get("magnitude", 0.0)),
		provisional,
		WeightVectorEngineScript.MODE_RELEASE_PROVISIONAL
	)
	var rationale: String = "Release human override; restore provisional Weight."
	await commit_ascription(
		host,
		host._selected_closure_id,
		WeightVectorEngineScript.KIND_WEIGHT_OVERRIDE,
		payload,
		rationale
	)

static func commit_ascription(
	host: Node,
	closure_id: String,
	kind: String,
	payload: Dictionary,
	rationale: String
) -> void:
	var body := {
		"kind": kind,
		"by": {"kind": "person", "id": host.actor_id, "label": host.actor_label},
		"payload": payload,
		"rationale": rationale,
	}
	var existing_pre: Array = host._ascriptions_by_id.get(closure_id, []) if typeof(host._ascriptions_by_id.get(closure_id, [])) == TYPE_ARRAY else []
	var pre_edit_online: Dictionary = host._capture_nav_snapshot()
	pre_edit_online["edit_closure_id"] = closure_id
	pre_edit_online["pre_edit_ascriptions"] = existing_pre.duplicate(true)
	if host.hub != null and host.hub.has_method("stfx_store_post_ascription"):
		host._nav_proto.push_breadcrumb("pre_edit", "Before %s on %s" % [kind, closure_id], pre_edit_online)
		var result: Dictionary = await host.hub.stfx_store_post_ascription(closure_id, body)
		if not bool(result.get("ok", false)):
			if host._status_label:
				host._status_label.text = "Ascription failed: %s" % str(result.get("error", result.get("detail", "unknown")))
			return
		var rec: Dictionary = result.get("record", {}) if typeof(result.get("record", {})) == TYPE_DICTIONARY else {}
		host.override_committed.emit(closure_id, rec)
		# Refresh only the updated closure — never wipe the live canvas corpus.
		await host.refresh_closure_ids([closure_id])
		host.select_closure(closure_id)
		host._nav_proto.clear_pending_edit_delta(closure_id)
		var online_w: Dictionary = host.get_weight(closure_id)
		var online_m: float = float((online_w.get("effective", {}) as Dictionary).get("magnitude", 0.0))
		host._nav_proto.record_checkpoint(GameNavPrototypeScript.CP_COMMITTED_EDIT, "Committed %s on %s" % [kind, closure_id], {"closure_id": closure_id, "kind": kind, "effective_magnitude": online_m})
		host._nav_proto.mark_current_session_attribution(closure_id, online_m, rationale, str(rec.get("ascription_id", "")))
		host.weight_updated.emit(closure_id, online_w)
		return
	# Offline / fixture mode: append locally.
	var local_record := {
		"ascription_id": "asc_local_%d" % Time.get_unix_time_from_system(),
		"kind": kind,
		"by": body["by"],
		"payload": payload,
		"rationale": rationale,
		"created_at": Time.get_datetime_string_from_system(true, true),
	}
	var existing: Array = host._ascriptions_by_id.get(closure_id, []) if typeof(host._ascriptions_by_id.get(closure_id, [])) == TYPE_ARRAY else []
	var pre_edit_snap: Dictionary = host._capture_nav_snapshot()
	pre_edit_snap["edit_closure_id"] = closure_id
	pre_edit_snap["pre_edit_ascriptions"] = existing.duplicate(true)
	host._nav_proto.push_breadcrumb("pre_edit", "Before %s on %s" % [kind, closure_id], pre_edit_snap)
	existing.append(local_record)
	host._ascriptions_by_id[closure_id] = existing
	var signals: Dictionary = host._signals_by_id.get(closure_id, {}) if typeof(host._signals_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {}
	var active: Dictionary = WeightVectorEngineScript.active_weight_override_from_ascriptions(existing)
	var quarantined: bool = WeightVectorEngineScript.is_human_quarantined_from_ascriptions(existing)
	host._weights_by_id[closure_id] = WeightVectorEngineScript.compute_from_signals(
		signals, {}, active, quarantined
	)
	host._rebuild_visuals()
	host.select_closure(closure_id)
	host._nav_proto.clear_pending_edit_delta(closure_id)
	var updated_w: Dictionary = host.get_weight(closure_id)
	var eff_m: float = float((updated_w.get("effective", {}) as Dictionary).get("magnitude", 0.0))
	host._nav_proto.record_checkpoint(GameNavPrototypeScript.CP_COMMITTED_EDIT, "Committed %s on %s" % [kind, closure_id], {"closure_id": closure_id, "kind": kind, "effective_magnitude": eff_m})
	host._nav_proto.mark_current_session_attribution(closure_id, eff_m, rationale, str(local_record.get("ascription_id", "")))
	host.override_committed.emit(closure_id, local_record)
	host.weight_updated.emit(closure_id, updated_w)


static func rewind_to_breadcrumb(host: Node, index: int) -> Dictionary:
	var bc: Dictionary = host._nav_proto.get_breadcrumb(index)
	if bc.is_empty():
		return {"ok": false, "error": "invalid_index"}
	var snap: Dictionary = bc.get("snapshot", {})
	host._stance = NavStanceScript.with_updates(host._stance, {
		"t_offset": float(snap.get("t_offset", 0.0)),
		"y_stratum": float(snap.get("y_stratum", 0.0)),
		"z_scale": float(snap.get("z_scale", 0.55)),
	})
	if host._rig:
		host._rig.set_z_scale(float(snap.get("z_scale", 0.55)), false)
	host._orbit_yaw = float(snap.get("orbit_yaw", host._orbit_yaw))
	host._orbit_pitch = float(snap.get("orbit_pitch", host._orbit_pitch))
	host._orbit_radius = float(snap.get("orbit_radius", host._orbit_radius))
	var edit_cid: String = str(snap.get("edit_closure_id", ""))
	if not edit_cid.is_empty() and snap.has("pre_edit_ascriptions"):
		var restored: Array = (snap.get("pre_edit_ascriptions", []) as Array).duplicate(true)
		host._ascriptions_by_id[edit_cid] = restored
		var sigs: Dictionary = host._signals_by_id.get(edit_cid, {})
		var active: Dictionary = WeightVectorEngineScript.active_weight_override_from_ascriptions(restored)
		var quarantined: bool = WeightVectorEngineScript.is_human_quarantined_from_ascriptions(restored)
		host._weights_by_id[edit_cid] = WeightVectorEngineScript.compute_from_signals(sigs, {}, active, quarantined)
		host._nav_proto.clear_pending_edit_delta(edit_cid)
	host._proj_h = str(snap.get("h_axis", host._proj_h))
	host._proj_v = str(snap.get("v_axis", host._proj_v))
	host._proj_preset = str(snap.get("preset", host._proj_preset))
	host._proj_blend = 1.0
	host._rebuild_visuals()
	host._refresh_axis_labels()
	host._apply_camera()
	return {"ok": true, "index": index, "kind": str(bc.get("kind", "")), "label": str(bc.get("label", ""))}
