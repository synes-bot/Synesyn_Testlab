extends Control
## Clean 3D Pattern Space sandbox: Weight axis (Phase 1) + multiplane Z dolly
## / CDCP four-entity chunking (Phase 2). Free of legacy 2D panel clutter.

const WeightVectorEngineScript = preload(
	"res://addons/synaxes/scripts/pattern_space/weight_vector_engine.gd"
)
const MultiplaneCameraRigScript = preload(
	"res://addons/synaxes/scripts/pattern_space/multiplane_camera_rig.gd"
)
const ChunkAggregatorScript = preload(
	"res://addons/synaxes/scripts/pattern_space/chunk_aggregator.gd"
)

signal weight_updated(closure_id: String, weight: Dictionary)
signal override_committed(closure_id: String, ascription: Dictionary)
signal override_rejected(closure_id: String, reason: String)
signal focal_plane_changed(plane_idx: int, z_scale: float)

@onready var _viewport: SubViewport = $SandboxSplit/ViewportPane/SubViewportContainer/SubViewport
@onready var _world_root: Node3D = $SandboxSplit/ViewportPane/SubViewportContainer/SubViewport/WorldRoot
@onready var _node_container: Node3D = $SandboxSplit/ViewportPane/SubViewportContainer/SubViewport/WorldRoot/NodeContainer
@onready var _camera: Camera3D = $SandboxSplit/ViewportPane/SubViewportContainer/SubViewport/WorldRoot/Camera3D
@onready var _floor_plane: MeshInstance3D = $SandboxSplit/ViewportPane/SubViewportContainer/SubViewport/WorldRoot/FloorPlane
@onready var _audit_toggle: CheckButton = $SandboxSplit/InspectorPane/InspectorMargin/InspectorVBox/AuditLensToggle
@onready var _status_label: Label = $SandboxSplit/InspectorPane/InspectorMargin/InspectorVBox/StatusLabel
@onready var _z_label: Label = $SandboxSplit/InspectorPane/InspectorMargin/InspectorVBox/ZScaleLabel
@onready var _z_slider: HSlider = $SandboxSplit/InspectorPane/InspectorMargin/InspectorVBox/ZScaleSlider
@onready var _selection_title: Label = $SandboxSplit/InspectorPane/InspectorMargin/InspectorVBox/SelectionTitle
@onready var _component_label: Label = $SandboxSplit/InspectorPane/InspectorMargin/InspectorVBox/ComponentBreakdown
@onready var _rules_label: Label = $SandboxSplit/InspectorPane/InspectorMargin/InspectorVBox/RuleReasons
@onready var _magnitude_slider: HSlider = $SandboxSplit/InspectorPane/InspectorMargin/InspectorVBox/OverrideRow/MagnitudeSlider
@onready var _rationale_edit: TextEdit = $SandboxSplit/InspectorPane/InspectorMargin/InspectorVBox/RationaleEdit
@onready var _override_button: Button = $SandboxSplit/InspectorPane/InspectorMargin/InspectorVBox/OverrideRow/OverrideButton
@onready var _revert_button: Button = $SandboxSplit/InspectorPane/InspectorMargin/InspectorVBox/OverrideRow/RevertButton

var hub: Object = null
var actor_id: String = "local_user"
var actor_label: String = "Local User"

var _weights_by_id: Dictionary = {}
var _signals_by_id: Dictionary = {}
var _ascriptions_by_id: Dictionary = {}
var _visual_nodes: Dictionary = {}
var _selected_closure_id: String = ""
var _show_gated: bool = false
var _orbit_yaw: float = 0.35
var _orbit_pitch: float = -0.55
var _orbit_radius: float = 12.0
var _rig: RefCounted = null
var _prefix_row: Array = []
var _prefix_col: Array = []
var _occupancy_cells: Array = []
var _focus_frame: Dictionary = {}
var _seed_spec: Dictionary = {"lexicon": "ifa_odu", "family": "primary", "depth": 3}


func _ready() -> void:
	_rig = MultiplaneCameraRigScript.new()
	_rig.configure(5, 0.08)
	_rig.focal_plane_changed.connect(_on_focal_plane_changed)
	_ensure_floor_plane()
	if _audit_toggle:
		_audit_toggle.toggled.connect(_on_audit_toggled)
	if _override_button:
		_override_button.pressed.connect(_on_override_pressed)
	if _revert_button:
		_revert_button.pressed.connect(_on_revert_pressed)
	if _z_slider:
		_z_slider.value = _rig.z_scale
		_z_slider.value_changed.connect(_on_z_slider_changed)
	_update_inspector(null)
	_refresh_z_label()
	_apply_camera()
	set_process(true)
	set_process_input(true)


func _process(delta: float) -> void:
	if _rig == null:
		return
	_rig.tick(delta)
	_orbit_radius = lerpf(18.0, 6.0, 1.0 - float(_rig.z_scale))
	_apply_camera()


func _ensure_floor_plane() -> void:
	if _floor_plane == null:
		return
	if _floor_plane.mesh == null:
		var plane := PlaneMesh.new()
		plane.size = Vector2(80.0, 80.0)
		_floor_plane.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.97, 0.97, 0.98, 1.0)
	floor_mat.roughness = 0.95
	_floor_plane.material_override = floor_mat


func bind_hub(hub_client: Object) -> void:
	hub = hub_client


func set_actor(person_id: String, display_label: String = "") -> void:
	actor_id = String(person_id).strip_edges()
	actor_label = String(display_label).strip_edges()
	if actor_label.is_empty():
		actor_label = actor_id


func load_from_hub() -> Dictionary:
	if hub == null or not hub.has_method("stfx_store_list_closures"):
		return {"ok": false, "error": "hub client unavailable"}
	var listed: Dictionary = await hub.stfx_store_list_closures()
	if not bool(listed.get("ok", false)):
		return listed
	var closures: Array = listed.get("closures", []) if typeof(listed.get("closures", [])) == TYPE_ARRAY else []
	var ids: Array = []
	for item_any in closures:
		if typeof(item_any) != TYPE_DICTIONARY:
			continue
		var cid: String = String(item_any.get("closure_id", "")).strip_edges()
		if not cid.is_empty():
			ids.append(cid)
	return await load_closure_ids(ids)


func load_closure_ids(closure_ids: Array) -> Dictionary:
	if hub == null or not hub.has_method("stfx_store_get_closure_signals_batch"):
		return {"ok": false, "error": "hub client unavailable"}
	var batch: Dictionary = await hub.stfx_store_get_closure_signals_batch(closure_ids)
	if not bool(batch.get("ok", false)):
		return batch
	var signals_list: Array = batch.get("signals", []) if typeof(batch.get("signals", [])) == TYPE_ARRAY else []
	var ascriptions_map: Dictionary = {}
	for signals_any in signals_list:
		if typeof(signals_any) != TYPE_DICTIONARY:
			continue
		var cid: String = String(signals_any.get("closure_id", "")).strip_edges()
		if cid.is_empty():
			continue
		var listed: Dictionary = {"ok": true, "ascriptions": []}
		if hub.has_method("stfx_store_list_ascriptions"):
			listed = await hub.stfx_store_list_ascriptions(cid, "weight_override")
		ascriptions_map[cid] = listed.get("ascriptions", []) if typeof(listed.get("ascriptions", [])) == TYPE_ARRAY else []
	return apply_signal_fixtures(signals_list, ascriptions_map)


func apply_signal_fixtures(signals_list: Array, ascriptions_map: Dictionary = {}) -> Dictionary:
	_signals_by_id.clear()
	_ascriptions_by_id.clear()
	_weights_by_id.clear()
	for signals_any in signals_list:
		if typeof(signals_any) != TYPE_DICTIONARY:
			continue
		var signals: Dictionary = signals_any
		var cid: String = String(signals.get("closure_id", "")).strip_edges()
		if cid.is_empty():
			continue
		_signals_by_id[cid] = signals
		var ascriptions: Array = ascriptions_map.get(cid, []) if typeof(ascriptions_map.get(cid, [])) == TYPE_ARRAY else []
		_ascriptions_by_id[cid] = ascriptions
		var active: Dictionary = WeightVectorEngineScript.active_weight_override_from_ascriptions(ascriptions)
		_weights_by_id[cid] = WeightVectorEngineScript.compute_from_signals(signals, {}, active)
	await _refresh_occupancy_window()
	_rebuild_visuals()
	_update_status()
	return {"ok": true, "count": _weights_by_id.size(), "weights": _weights_by_id.duplicate(true)}


func get_weight(closure_id: String) -> Dictionary:
	return _weights_by_id.get(closure_id, {}) if typeof(_weights_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {}


func get_focus_frame() -> Dictionary:
	return _focus_frame.duplicate(true)


func set_z_scale(value: float) -> void:
	if _rig == null:
		return
	_rig.set_z_scale(value)
	if _z_slider:
		_z_slider.set_value_no_signal(_rig.z_scale)
	_refresh_z_label()
	await _refresh_occupancy_window()
	_rebuild_visuals()


func _update_status() -> void:
	if _status_label == null:
		return
	var entities: Array = _focus_frame.get("entities", []) if typeof(_focus_frame.get("entities", [])) == TYPE_ARRAY else []
	_status_label.text = "Closures: %d  |  Focus entities: %d  |  Plane %d  |  Audit: %s" % [
		_weights_by_id.size(),
		entities.size(),
		int(_rig.snap_plane_index) if _rig else 0,
		"ON" if _show_gated else "OFF",
	]


func _refresh_z_label() -> void:
	if _z_label == null or _rig == null:
		return
	var discrete: Dictionary = _rig.continuous_to_discrete()
	_z_label.text = "Z %.2f (%s) · plane %d · τ=%.2f" % [
		float(_rig.z_scale),
		str(discrete.get("pole", "")),
		int(_rig.snap_plane_index),
		float(discrete.get("blend_tau", 0.0)),
	]


func _on_z_slider_changed(value: float) -> void:
	await set_z_scale(value)


func _on_focal_plane_changed(plane_idx: int, z_value: float) -> void:
	focal_plane_changed.emit(plane_idx, z_value)
	_refresh_z_label()
	_update_status()


func _refresh_occupancy_window() -> void:
	_occupancy_cells = []
	if _rig == null:
		return
	var discrete: Dictionary = _rig.continuous_to_discrete()
	var level: int = maxi(1, int(discrete.get("level_lo", 1)) + 1)
	if hub != null and hub.has_method("closure_occupancy_window"):
		var uv_samples: Array = []
		for i in range(16):
			var t: float = float(i) / 16.0
			uv_samples.append([t, t])
			uv_samples.append([t, 1.0 - t])
		var occ: Dictionary = await hub.closure_occupancy_window({
			"level": level,
			"prefix_row": _prefix_row,
			"prefix_col": _prefix_col,
			"base": 4,
			"sparse": true,
			"uv": uv_samples,
			"lexicon": str(_seed_spec.get("lexicon", "ifa_odu")),
			"family": str(_seed_spec.get("family", "primary")),
		})
		if bool(occ.get("ok", false)):
			_occupancy_cells = occ.get("cells", []) if typeof(occ.get("cells", [])) == TYPE_ARRAY else []
	# Offline fixture: fabricate up to 4 occupancy cells from weight ranks.
	if _occupancy_cells.is_empty() and _weights_by_id.size() > 4:
		for i in range(mini(4, _weights_by_id.size())):
			_occupancy_cells.append({"row": i % 2, "col": int(i / 2), "count": 2})


func _rebuild_visuals() -> void:
	for child in _node_container.get_children():
		child.queue_free()
	_visual_nodes.clear()
	var weighted: Array = []
	for cid_any in _weights_by_id.keys():
		weighted.append(_weights_by_id[cid_any])
	_focus_frame = ChunkAggregatorScript.aggregate_focus_frame(
		weighted,
		occupancy_cells=_occupancy_cells,
		prefix_row=_prefix_row,
		prefix_col=_prefix_col,
		show_gated=_show_gated
	)
	var entities: Array = _focus_frame.get("entities", []) if typeof(_focus_frame.get("entities", [])) == TYPE_ARRAY else []
	var index: int = 0
	for entity_any in entities:
		if typeof(entity_any) != TYPE_DICTIONARY:
			continue
		var entity: Dictionary = entity_any
		var node: Node3D = _make_entity_node(entity, index)
		_node_container.add_child(node)
		var key: String = str(entity.get("closure_id", "chunk_%d" % index))
		_visual_nodes[key] = node
		index += 1
	# Cross-plane salience bleed for Maximum-weight closures not in focus frame.
	if _rig != null:
		for cid_any in _weights_by_id.keys():
			var cid: String = String(cid_any)
			if _visual_nodes.has(cid):
				continue
			var weight: Dictionary = _weights_by_id[cid]
			var effective: Dictionary = weight.get("effective", {}) if typeof(weight.get("effective", {})) == TYPE_DICTIONARY else {}
			var mag: float = float(effective.get("magnitude", 0.0))
			if _rig.should_salience_bleed(mag, 1):
				var beacon: Node3D = _make_closure_node(cid, weight, index)
				beacon.scale = Vector3.ONE * 0.55
				_node_container.add_child(beacon)
				_visual_nodes["bleed_%s" % cid] = beacon
				index += 1
	_update_status()
	_apply_camera()


func _make_entity_node(entity: Dictionary, index: int) -> Node3D:
	if bool(entity.get("is_singular", false)):
		var cid: String = str(entity.get("closure_id", ""))
		var weight: Dictionary = entity.get("weight", {}) if typeof(entity.get("weight", {})) == TYPE_DICTIONARY else get_weight(cid)
		return _make_closure_node(cid, weight, index)
	# Manifold summary chunk
	var root := Node3D.new()
	root.name = "Chunk_%d" % index
	var angle: float = float(index) * 0.85
	var radius: float = 2.5 + float(index % 4) * 0.65
	root.position = Vector3(cos(angle) * radius, 0.35, sin(angle) * radius)
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	var mag: float = float(entity.get("effective_magnitude", 0.4))
	box.size = Vector3(0.7 + mag * 0.4, 0.35, 0.7 + mag * 0.4)
	body.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.78, 0.85, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.6, 0.75)
	mat.emission_energy = 0.35 + mag
	body.material_override = mat
	root.add_child(body)
	var label := Label3D.new()
	label.text = str(entity.get("badge", "chunk"))
	label.font_size = 26
	label.outline_size = 6
	label.pixel_size = 0.01
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0.0, 0.55, 0.0)
	root.add_child(label)
	var pick := StaticBody3D.new()
	pick.name = "PickBody"
	pick.collision_layer = 1
	pick.input_ray_pickable = true
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = box.size
	shape.shape = box_shape
	pick.add_child(shape)
	pick.set_meta("entity", entity)
	pick.set_meta("closure_id", "")
	root.add_child(pick)
	return root


func _make_closure_node(closure_id: String, weight: Dictionary, index: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Closure_%s" % closure_id
	var angle: float = float(index) * 0.85
	var radius: float = 2.5 + float(index % 4) * 0.65
	root.position = Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)

	var effective: Dictionary = weight.get("effective", {}) if typeof(weight.get("effective", {})) == TYPE_DICTIONARY else {}
	var magnitude: float = float(effective.get("magnitude", 0.0))
	var visual_state: String = str(weight.get("visual_state", WeightVectorEngineScript.VISUAL_PROVISIONAL))
	var provisional: Dictionary = weight.get("provisional", {}) if typeof(weight.get("provisional", {})) == TYPE_DICTIONARY else {}
	var dominant: String = str(provisional.get("dominant_factor", WeightVectorEngineScript.FACTOR_NONE))

	var body := MeshInstance3D.new()
	body.name = "Body"
	var sphere := SphereMesh.new()
	sphere.radius = 0.28 + magnitude * 0.45
	sphere.height = sphere.radius * 2.0
	body.mesh = sphere
	body.material_override = _body_material(visual_state, magnitude, dominant)
	root.add_child(body)

	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	var ring := SphereMesh.new()
	ring.radius = sphere.radius + 0.16
	ring.height = ring.radius * 2.0
	halo.mesh = ring
	halo.scale = Vector3(1.0, 0.18, 1.0)
	halo.material_override = _halo_material(visual_state, dominant, float(effective.get("override_delta", 0.0)))
	root.add_child(halo)

	if visual_state == WeightVectorEngineScript.VISUAL_HUMAN_ASCRIBED:
		var tick := MeshInstance3D.new()
		tick.name = "DeltaTick"
		var box := BoxMesh.new()
		var delta: float = float(effective.get("override_delta", 0.0))
		box.size = Vector3(0.08, 0.08, 0.35 + absf(delta) * 0.4)
		tick.mesh = box
		tick.position = Vector3(sphere.radius + 0.35, 0.0, 0.0)
		var tick_mat := StandardMaterial3D.new()
		tick_mat.albedo_color = Color(0.15, 0.75, 0.35) if delta >= 0.0 else Color(0.85, 0.25, 0.2)
		tick_mat.emission_enabled = true
		tick_mat.emission = tick_mat.albedo_color
		tick_mat.emission_energy = 0.8
		tick.material_override = tick_mat
		root.add_child(tick)

	var label := Label3D.new()
	label.name = "Label"
	label.text = closure_id
	label.font_size = 28
	label.outline_size = 6
	label.pixel_size = 0.01
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0.0, sphere.radius + 0.55, 0.0)
	root.add_child(label)

	var body_pick := StaticBody3D.new()
	body_pick.name = "PickBody"
	body_pick.collision_layer = 1
	body_pick.input_ray_pickable = true
	var shape := CollisionShape3D.new()
	var sphere_shape := SphereShape3D.new()
	sphere_shape.radius = sphere.radius
	shape.shape = sphere_shape
	body_pick.add_child(shape)
	body_pick.set_meta("closure_id", closure_id)
	root.add_child(body_pick)
	return root


func _body_material(visual_state: String, magnitude: float, dominant: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	if visual_state == WeightVectorEngineScript.VISUAL_HARD_EXCLUDED:
		# Hollow / quarantined look for Audit Lens (no glow).
		material.albedo_color = Color(0.55, 0.55, 0.58, 0.18)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		return material
	var base: Color = _dominant_color(dominant)
	base.a = 0.85
	material.albedo_color = base.lightened(0.15 * (1.0 - magnitude))
	material.emission_enabled = true
	material.emission = base
	material.emission_energy = 0.25 + magnitude * 1.4
	material.metallic = 0.15
	material.roughness = 0.55
	return material


func _halo_material(visual_state: String, dominant: String, override_delta: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	var tint: Color = _dominant_color(dominant)
	if visual_state == WeightVectorEngineScript.VISUAL_HARD_EXCLUDED:
		material.albedo_color = Color(0.45, 0.45, 0.5, 0.3)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		return material
	if visual_state == WeightVectorEngineScript.VISUAL_HUMAN_ASCRIBED:
		# Solid crisp outer ring for human ascription.
		material.albedo_color = Color(0.95, 0.95, 0.98, 0.95)
		material.emission_enabled = true
		material.emission = Color(0.9, 0.9, 1.0) if override_delta >= 0.0 else Color(1.0, 0.7, 0.65)
		material.emission_energy = 0.9
		material.roughness = 0.25
		return material
	# Provisional: translucent dominant-tint halo (dashed/proposal feel).
	tint.a = 0.45
	material.albedo_color = tint
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy = 0.35
	return material


func _dominant_color(dominant: String) -> Color:
	match dominant:
		WeightVectorEngineScript.FACTOR_PROVENANCE:
			return Color(0.35, 0.55, 0.95)
		WeightVectorEngineScript.FACTOR_ADMISSIBILITY:
			return Color(0.2, 0.75, 0.55)
		WeightVectorEngineScript.FACTOR_RELATIONAL:
			return Color(0.85, 0.55, 0.2)
		_:
			return Color(0.65, 0.65, 0.7)


func _on_audit_toggled(pressed: bool) -> void:
	_show_gated = pressed
	_rebuild_visuals()
	_update_status()
	if _selected_closure_id != "":
		_update_inspector(get_weight(_selected_closure_id))


func select_closure(closure_id: String) -> void:
	_selected_closure_id = String(closure_id).strip_edges()
	_update_inspector(get_weight(_selected_closure_id))


func _update_inspector(weight: Variant) -> void:
	if weight == null or typeof(weight) != TYPE_DICTIONARY or weight.is_empty():
		if _selection_title:
			_selection_title.text = "No closure selected"
		if _component_label:
			_component_label.text = "Select a closure in the field."
		if _rules_label:
			_rules_label.text = ""
		if _override_button:
			_override_button.disabled = true
		if _revert_button:
			_revert_button.disabled = true
		return

	var w: Dictionary = weight
	var provisional: Dictionary = w.get("provisional", {}) if typeof(w.get("provisional", {})) == TYPE_DICTIONARY else {}
	var effective: Dictionary = w.get("effective", {}) if typeof(w.get("effective", {})) == TYPE_DICTIONARY else {}
	var components: Dictionary = provisional.get("components", {}) if typeof(provisional.get("components", {})) == TYPE_DICTIONARY else {}
	var visual_state: String = str(w.get("visual_state", ""))
	if _selection_title:
		_selection_title.text = "%s  ·  %s" % [str(w.get("closure_id", "")), visual_state]
	if _component_label:
		_component_label.text = (
			"Provisional M=%.3f (%s)\nP=%.2f  A=%.2f  R=%.2f\nDominant: %s\nEffective M=%.3f  Δ=%+.3f"
			% [
				float(provisional.get("magnitude", 0.0)),
				str(provisional.get("pole", "")),
				float(components.get("provenance", 0.0)),
				float(components.get("admissibility", 0.0)),
				float(components.get("relational", 0.0)),
				str(provisional.get("dominant_factor", "")),
				float(effective.get("magnitude", 0.0)),
				float(effective.get("override_delta", 0.0)),
			]
		)
	var rules: Array = w.get("excluded_sources", []) if typeof(w.get("excluded_sources", [])) == TYPE_ARRAY else []
	if _rules_label:
		if rules.is_empty():
			_rules_label.text = "ADR 0016: no structured exclusions."
		else:
			var lines: PackedStringArray = PackedStringArray()
			for rule_any in rules:
				if typeof(rule_any) != TYPE_DICTIONARY:
					continue
				var rule: Dictionary = rule_any
				lines.append("%s (%s): %s" % [
					str(rule.get("rule_id", "")),
					str(rule.get("rule_category", "")),
					str(rule.get("reason", "")),
				])
			_rules_label.text = "\n".join(lines)
	var can_override: bool = bool(w.get("can_override", false))
	if _magnitude_slider:
		_magnitude_slider.editable = can_override
		_magnitude_slider.value = float(effective.get("magnitude", provisional.get("magnitude", 0.0)))
	if _override_button:
		_override_button.disabled = not can_override
	if _revert_button:
		_revert_button.disabled = not (can_override and bool(effective.get("has_human_override", false)))
	if _rationale_edit and not can_override:
		_rationale_edit.placeholder_text = "Hard-excluded: weight override disabled (change provenance/policy)."


func _on_override_pressed() -> void:
	if _selected_closure_id.is_empty():
		return
	var weight: Dictionary = get_weight(_selected_closure_id)
	if weight.is_empty():
		return
	if not bool(weight.get("can_override", false)):
		var reason: String = "Hard ADR 0016 exclusion blocks weight override."
		override_rejected.emit(_selected_closure_id, reason)
		if _status_label:
			_status_label.text = reason
		return
	var rationale: String = String(_rationale_edit.text).strip_edges() if _rationale_edit else ""
	if rationale.is_empty():
		if _status_label:
			_status_label.text = "Rationale is required for human ascription."
		return
	var provisional: Dictionary = weight.get("provisional", {}) if typeof(weight.get("provisional", {})) == TYPE_DICTIONARY else {}
	var magnitude: float = float(_magnitude_slider.value) if _magnitude_slider else float(provisional.get("magnitude", 0.0))
	var payload: Dictionary = WeightVectorEngineScript.build_override_payload(magnitude, provisional, "human_override")
	await _commit_ascription(_selected_closure_id, payload, rationale)


func _on_revert_pressed() -> void:
	if _selected_closure_id.is_empty():
		return
	var weight: Dictionary = get_weight(_selected_closure_id)
	if weight.is_empty() or not bool(weight.get("can_override", false)):
		return
	var provisional: Dictionary = weight.get("provisional", {}) if typeof(weight.get("provisional", {})) == TYPE_DICTIONARY else {}
	var payload: Dictionary = WeightVectorEngineScript.build_override_payload(
		float(provisional.get("magnitude", 0.0)),
		provisional,
		"release_to_provisional"
	)
	var rationale: String = "Release human override; restore provisional Weight."
	await _commit_ascription(_selected_closure_id, payload, rationale)


func _commit_ascription(closure_id: String, payload: Dictionary, rationale: String) -> void:
	var body := {
		"kind": "weight_override",
		"by": {"kind": "person", "id": actor_id, "label": actor_label},
		"payload": payload,
		"rationale": rationale,
	}
	if hub != null and hub.has_method("stfx_store_post_ascription"):
		var result: Dictionary = await hub.stfx_store_post_ascription(closure_id, body)
		if not bool(result.get("ok", false)):
			if _status_label:
				_status_label.text = "Ascription failed: %s" % str(result.get("error", result.get("detail", "unknown")))
			return
		override_committed.emit(closure_id, result.get("record", {}) if typeof(result.get("record", {})) == TYPE_DICTIONARY else {})
		await load_closure_ids([closure_id])
		select_closure(closure_id)
		weight_updated.emit(closure_id, get_weight(closure_id))
		return
	# Offline / fixture mode: append locally.
	var local_record := {
		"ascription_id": "asc_local_%d" % Time.get_unix_time_from_system(),
		"kind": "weight_override",
		"by": body["by"],
		"payload": payload,
		"rationale": rationale,
		"created_at": Time.get_datetime_string_from_system(true, true),
	}
	var existing: Array = _ascriptions_by_id.get(closure_id, []) if typeof(_ascriptions_by_id.get(closure_id, [])) == TYPE_ARRAY else []
	existing.append(local_record)
	_ascriptions_by_id[closure_id] = existing
	var signals: Dictionary = _signals_by_id.get(closure_id, {}) if typeof(_signals_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {}
	var active: Dictionary = WeightVectorEngineScript.active_weight_override_from_ascriptions(existing)
	_weights_by_id[closure_id] = WeightVectorEngineScript.compute_from_signals(signals, {}, active)
	_rebuild_visuals()
	select_closure(closure_id)
	override_committed.emit(closure_id, local_record)
	weight_updated.emit(closure_id, get_weight(closure_id))


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_pick_at(event.position)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var motion: InputEventMouseMotion = event
		_orbit_yaw -= motion.relative.x * 0.005
		_orbit_pitch = clampf(_orbit_pitch - motion.relative.y * 0.005, -1.2, -0.15)
		_apply_camera()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if event.shift_pressed and _rig != null:
				await set_z_scale(_rig.z_scale - 0.05)
			else:
				_orbit_radius = maxf(4.0, _orbit_radius - 0.6)
				_apply_camera()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if event.shift_pressed and _rig != null:
				await set_z_scale(_rig.z_scale + 0.05)
			else:
				_orbit_radius = minf(28.0, _orbit_radius + 0.6)
				_apply_camera()


func _pick_at(screen_pos: Vector2) -> void:
	if _viewport == null or _camera == null:
		return
	var local_pos: Vector2 = screen_pos
	var container: SubViewportContainer = _viewport.get_parent() as SubViewportContainer
	if container:
		local_pos = container.get_local_mouse_position()
	var from: Vector3 = _camera.project_ray_origin(local_pos)
	var dir: Vector3 = _camera.project_ray_normal(local_pos)
	var space: PhysicsDirectSpaceState3D = _world_root.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * 1000.0)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return
	var collider: Object = hit.get("collider")
	if collider == null:
		return
	if collider.has_meta("entity"):
		var entity: Dictionary = collider.get_meta("entity")
		await _drill_into_entity(entity)
		return
	var cid: String = ""
	if collider.has_meta("closure_id"):
		cid = String(collider.get_meta("closure_id"))
	elif collider.get_parent() and collider.get_parent().has_meta("closure_id"):
		cid = String(collider.get_parent().get_meta("closure_id"))
	if not cid.is_empty():
		select_closure(cid)


func _drill_into_entity(entity: Dictionary) -> void:
	if _rig == null:
		return
	var target: Dictionary = ChunkAggregatorScript.drill_down_target(entity, float(_rig.z_scale))
	_prefix_row = target.get("prefix_row", []) if typeof(target.get("prefix_row", [])) == TYPE_ARRAY else []
	_prefix_col = target.get("prefix_col", []) if typeof(target.get("prefix_col", [])) == TYPE_ARRAY else []
	var cid: String = str(target.get("closure_id", ""))
	await set_z_scale(float(target.get("target_z", 0.0)))
	if not cid.is_empty():
		select_closure(cid)
		if hub != null and hub.has_method("closure_collapse"):
			# Singular grain: collapse + signals already hydrated for Weight inspector.
			await hub.closure_collapse(0, _seed_spec, int(_seed_spec.get("depth", 3)))


func _apply_camera() -> void:
	if _camera == null:
		return
	var target := Vector3.ZERO
	var offset := Vector3(
		sin(_orbit_yaw) * cos(_orbit_pitch),
		sin(_orbit_pitch) * -1.0,
		cos(_orbit_yaw) * cos(_orbit_pitch)
	) * _orbit_radius
	# Keep a top-down-biased orbit over the white field.
	_camera.position = target + offset + Vector3(0.0, 2.5, 0.0)
	_camera.look_at(target, Vector3.UP)
