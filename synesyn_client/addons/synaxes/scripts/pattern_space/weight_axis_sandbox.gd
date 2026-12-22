extends Control
## Four-axis Closure Map sandbox: Weight + Z (Phases 1–2) + Overton/T +
## Y/Proxistance/dual-grid (Phases 3–4). Free of legacy 2D panel clutter.

const WeightVectorEngineScript = preload(
	"res://addons/synaxes/scripts/pattern_space/weight_vector_engine.gd"
)
const MultiplaneCameraRigScript = preload(
	"res://addons/synaxes/scripts/pattern_space/multiplane_camera_rig.gd"
)
const ChunkAggregatorScript = preload(
	"res://addons/synaxes/scripts/pattern_space/chunk_aggregator.gd"
)
const NavStanceScript = preload(
	"res://addons/synaxes/scripts/pattern_space/nav_stance.gd"
)
const WindowOfOvertonScript = preload(
	"res://addons/synaxes/scripts/pattern_space/window_of_overton.gd"
)
const TAxisTimelineScript = preload(
	"res://addons/synaxes/scripts/pattern_space/t_axis_timeline.gd"
)
const YAxisStratifierScript = preload(
	"res://addons/synaxes/scripts/pattern_space/y_axis_stratifier.gd"
)
const ProxistanceOperatorScript = preload(
	"res://addons/synaxes/scripts/pattern_space/proxistance_operator.gd"
)
const DualGridControllerScript = preload(
	"res://addons/synaxes/scripts/pattern_space/dual_grid_controller.gd"
)
const SandboxVisualsScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_visuals.gd"
)
const AxisProjectionScript = preload(
	"res://addons/synaxes/scripts/pattern_space/axis_projection.gd"
)
const GameNavPrototypeScript = preload(
	"res://addons/synaxes/scripts/pattern_space/game_nav_prototype.gd"
)
const SynAxesThemeScript = preload("res://scripts/synaxes_theme.gd")
const SandboxHudControllerScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_hud_controller.gd"
)
const SandboxProxistanceBridgeScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_proxistance_bridge.gd"
)
const SandboxHubBridgeScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_hub_bridge.gd"
)
const SandboxCorpusLoaderScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_corpus_loader.gd"
)
const SandboxSensemakingBridgeScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_sensemaking_bridge.gd"
)

signal weight_updated(closure_id: String, weight: Dictionary)
signal override_committed(closure_id: String, ascription: Dictionary)
signal override_rejected(closure_id: String, reason: String)
signal focal_plane_changed(plane_idx: int, z_scale: float)
signal stance_changed(stance: Dictionary)
signal reanchor_committed(provenance: Dictionary)
signal projection_changed(h_axis: String, v_axis: String, preset: String)

@onready var _inspector_pane: Control = $SandboxSplit/InspectorPane
@onready var _viewport: SubViewport = $SandboxSplit/ViewportPane/ViewportStack/SubViewportContainer/SubViewport
@onready var _world_root: Node3D = $SandboxSplit/ViewportPane/ViewportStack/SubViewportContainer/SubViewport/WorldRoot
@onready var _node_container: Node3D = $SandboxSplit/ViewportPane/ViewportStack/SubViewportContainer/SubViewport/WorldRoot/NodeContainer
@onready var _camera: Camera3D = $SandboxSplit/ViewportPane/ViewportStack/SubViewportContainer/SubViewport/WorldRoot/Camera3D
@onready var _world_env: WorldEnvironment = $SandboxSplit/ViewportPane/ViewportStack/SubViewportContainer/SubViewport/WorldRoot/WorldEnvironment
@onready var _floor_plane: MeshInstance3D = $SandboxSplit/ViewportPane/ViewportStack/SubViewportContainer/SubViewport/WorldRoot/FloorPlane
@onready var _overton_hud_label: Label = $SandboxSplit/ViewportPane/ViewportStack/OvertonHudOverlay/OvertonHudLabel
@onready var _pole_left: Label = $SandboxSplit/ViewportPane/ViewportStack/OvertonHudOverlay/PoleLeft
@onready var _pole_right: Label = $SandboxSplit/ViewportPane/ViewportStack/OvertonHudOverlay/PoleRight
@onready var _pole_top: Label = $SandboxSplit/ViewportPane/ViewportStack/OvertonHudOverlay/PoleTop
@onready var _pole_bottom: Label = $SandboxSplit/ViewportPane/ViewportStack/OvertonHudOverlay/PoleBottom
@onready var _status_label: Label = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/StatusLabel
@onready var _overton_label: Label = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/OvertonLabel
@onready var _t_label: Label = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/TAxisLabel
@onready var _t_slider: HSlider = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/TAxisSlider
@onready var _y_label: Label = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/YAxisLabel
@onready var _y_slider: HSlider = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/YAxisSlider
@onready var _z_label: Label = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/ZScaleLabel
@onready var _z_slider: HSlider = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/ZScaleSlider
@onready var _selection_title: Label = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/SelectionTitle
@onready var _component_label: Label = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/ComponentBreakdown
@onready var _rules_label: Label = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/RuleReasons
@onready var _magnitude_slider: HSlider = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/OverrideRow/MagnitudeSlider
@onready var _magnitude_readout: Label = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/OverrideRow/MagnitudeReadout
@onready var _rationale_edit: TextEdit = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/RationaleEdit
@onready var _override_button: Button = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/OverrideRow/OverrideButton
@onready var _revert_button: Button = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/OverrideRow/RevertButton
@onready var _quarantine_button: Button = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/QuarantineRow/QuarantineButton
@onready var _release_quarantine_button: Button = $SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox/QuarantineRow/ReleaseQuarantineButton

var hub: Object = null
var actor_id: String = "local_user"
var actor_label: String = "Local User"

var _weights_by_id: Dictionary = {}
var _signals_by_id: Dictionary = {}
var _ascriptions_by_id: Dictionary = {}
var _meta_by_id: Dictionary = {}
var _xyz_by_id: Dictionary = {}
var _visual_nodes: Dictionary = {}
var _tension_nodes: Array = []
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
var _stance: Dictionary = {}
var _overton: Dictionary = {}
var _lineage_by_id: Dictionary = {}
var _oscillating: bool = false
var _morph_t: float = 0.0
var _proj_h: String = AxisProjectionScript.AXIS_T
var _proj_v: String = AxisProjectionScript.AXIS_Y
var _proj_preset: String = AxisProjectionScript.PRESET_MULTIPLANE
var _proj_blend: float = 1.0
var _proj_from_by_id: Dictionary = {}
var _proj_to_by_id: Dictionary = {}
var _hud: Node = null
var _corpus: Node = null
var _sense: Node = null
var _rationale_for_closure_id: String = ""
var _listed_by_id: Dictionary = {}
var _nav_proto: RefCounted = GameNavPrototypeScript.new()
var _last_camera_target: Vector3 = Vector3.ZERO

func _ready() -> void:
	_stance = NavStanceScript.default_stance()
	_overton = WindowOfOvertonScript.empty_hud()
	_rig = MultiplaneCameraRigScript.new()
	_rig.configure(5, 0.08)
	_rig.focal_plane_changed.connect(_on_focal_plane_changed)
	_ensure_floor_plane()
	_bind_inspector_controls()
	_init_nordic_chrome()
	SandboxVisualsScript.ensure_reference_axes(_world_root)
	_ensure_override_above_fold()
	_update_inspector(null)
	_refresh_axis_labels()
	_apply_camera()
	set_process(true)
	set_process_input(true)
	_corpus = SandboxCorpusLoaderScript.new()
	_corpus.name = "SandboxCorpusLoader"
	add_child(_corpus)
	_corpus.configure(self)
	_sense = SandboxSensemakingBridgeScript.new()
	_sense.name = "SandboxSensemakingBridge"
	add_child(_sense)
	var sense_vbox: VBoxContainer = get_node_or_null(
		"SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox"
	) as VBoxContainer
	_sense.configure(self, sense_vbox)
	call_deferred("_bootstrap_hub_connection")

func _bind_inspector_controls() -> void:
	## Projection / Audit live solely in the top bar HUD.
	if _override_button:
		_override_button.pressed.connect(_on_override_pressed)
	if _revert_button:
		_revert_button.pressed.connect(_on_revert_pressed)
	if _quarantine_button:
		_quarantine_button.pressed.connect(_on_quarantine_pressed)
	if _release_quarantine_button:
		_release_quarantine_button.pressed.connect(_on_release_quarantine_pressed)
	if _magnitude_slider:
		_magnitude_slider.value_changed.connect(_on_magnitude_slider_changed)
		_refresh_magnitude_readout(float(_magnitude_slider.value), 0.0)
	if _z_slider:
		_z_slider.value = _rig.z_scale
		_z_slider.value_changed.connect(_on_z_slider_changed)
	if _t_slider:
		_t_slider.value_changed.connect(_on_t_slider_changed)
	if _y_slider:
		_y_slider.value_changed.connect(_on_y_slider_changed)

func _init_nordic_chrome() -> void:
	theme = SynAxesThemeScript.build_theme()
	SynAxesThemeScript.apply_world_environment(_world_env)
	_hud = SandboxHudControllerScript.new()
	_hud.name = "SandboxHudController"
	add_child(_hud)
	_hud.configure(self, _world_root, _viewport)
	_hud.build_chrome()
	_hud.apply_theme_to_control(self)
	SynAxesThemeScript.apply_text_edit_style(_rationale_edit)
	if _hud.has_method("bind_inspector_pane"):
		_hud.bind_inspector_pane(_inspector_pane)
	_hud.preset_requested.connect(func(preset_id: String) -> void: apply_projection_preset(preset_id))
	_hud.projection_axes_requested.connect(func(h_axis: String, v_axis: String) -> void: set_projection(h_axis, v_axis))
	_hud.audit_toggled.connect(func(pressed: bool) -> void: _set_audit_lens(pressed))
	_hud.drawer_toggled.connect(_on_hud_drawer_toggled)
	if _hud.has_signal("hub_reload_requested"):
		_hud.hub_reload_requested.connect(func() -> void: await connect_and_load_hub())
	if _hud.has_signal("hub_connect_requested"):
		_hud.hub_connect_requested.connect(_on_hub_connect_requested)
	if _hud.has_signal("corpus_filter_changed"):
		_hud.corpus_filter_changed.connect(func(_state: Dictionary) -> void: _rebuild_visuals())
	_set_inspector_drawer(false)
	# Legacy top Overton label — superseded by the bottom-left floating Overton pill.
	if _overton_hud_label:
		_overton_hud_label.visible = false
		_overton_hud_label.modulate.a = 0.0
	for pole in [_pole_left, _pole_right, _pole_top, _pole_bottom]:
		if pole:
			pole.add_theme_color_override("font_color", SynAxesThemeScript.color_ink_secondary())

func _on_hud_drawer_toggled(is_open: bool) -> void:
	_apply_inspector_visibility(is_open)
	_layout_overlay_poles(is_open)
	_refresh_axis_labels()

func _apply_inspector_visibility(is_open: bool) -> void:
	## Floating frosted card — never shrinks the full-bleed viewport.
	if _inspector_pane == null:
		return
	_inspector_pane.visible = is_open
	_inspector_pane.add_theme_stylebox_override("panel", SynAxesThemeScript.make_frosted_style(14))
	_ensure_override_above_fold()

func _ensure_override_above_fold() -> void:
	## Keep Weight Override controls reachable without deep scrolling.
	var vbox: VBoxContainer = get_node_or_null(
		"SandboxSplit/InspectorPane/InspectorMargin/InspectorScroll/InspectorVBox"
	) as VBoxContainer
	var overton_node: Node = vbox.get_node_or_null("OvertonLabel") if vbox else null
	if vbox == null or overton_node == null:
		return
	var insert_at: int = overton_node.get_index() + 1
	for child_name in [
		"SelectionTitle",
		"ComponentBreakdown",
		"RuleReasons",
		"RationaleEdit",
		"OverrideRow",
		"QuarantineRow",
	]:
		var child_node: Node = vbox.get_node_or_null(child_name)
		if child_node:
			vbox.move_child(child_node, insert_at)
			insert_at += 1

func _set_inspector_drawer(is_open: bool) -> void:
	_apply_inspector_visibility(is_open)
	if _hud and _hud.has_method("set_drawer_open"):
		_hud.set_drawer_open(is_open, false)

func get_hud_state() -> Dictionary:
	if _hud and _hud.has_method("get_state"):
		return _hud.get_state()
	return {"drawer_open": false, "inset_visible": false, "popout_open": false}

func _process(delta: float) -> void:
	if _rig == null:
		return
	_rig.tick(delta)
	_orbit_radius = lerpf(18.0, 6.0, 1.0 - float(_rig.z_scale))
	if str(_stance.get("grid_mode", "")) == NavStanceScript.GRID_DUAL_TENSION:
		_morph_t = clampf(_morph_t + delta * 0.35, 0.0, 1.0)
	else:
		_morph_t = 0.0
	_nav_proto.tick_thrum(delta)
	if _proj_blend < 1.0:
		_proj_blend = clampf(_proj_blend + delta / 0.35, 0.0, 1.0)
		_apply_projected_positions(_proj_blend)
		if _proj_blend >= 1.0:
			_rebuild_visuals()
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

func _bootstrap_hub_connection() -> void:
	if _corpus:
		await _corpus.bootstrap()

func connect_and_load_hub(force_reload: bool = true) -> Dictionary:
	if _corpus == null:
		return {"ok": false, "error": "corpus loader missing"}
	return await _corpus.connect_and_load_hub(force_reload)

func load_from_hub() -> Dictionary:
	if _corpus == null:
		return {"ok": false, "error": "corpus loader missing"}
	return await _corpus.load_from_hub()

func load_closure_ids(
	closure_ids: Array,
	replace_all: bool = true,
	listed_by_id: Dictionary = {}
) -> Dictionary:
	if _corpus == null:
		return {"ok": false, "error": "corpus loader missing"}
	return await _corpus.load_closure_ids(closure_ids, replace_all, listed_by_id)

func refresh_closure_ids(closure_ids: Array) -> Dictionary:
	## Upsert only the requested IDs — never wipe the rest of the live canvas.
	if _corpus == null:
		return {"ok": false, "error": "corpus loader missing"}
	return await _corpus.refresh_closure_ids(closure_ids)

func apply_signal_fixtures(
	signals_list: Array,
	ascriptions_map: Dictionary = {},
	replace_all: bool = true,
	listed_by_id: Dictionary = {}
) -> Dictionary:
	if _corpus == null:
		return {"ok": false, "error": "corpus loader missing"}
	return await _corpus.apply_signal_fixtures(signals_list, ascriptions_map, replace_all, listed_by_id)

func get_stance() -> Dictionary:
	return NavStanceScript.clamp_stance(_stance)

func get_overton() -> Dictionary:
	return _overton.duplicate(true)

func set_closure_meta(closure_id: String, meta: Dictionary) -> void:
	_meta_by_id[String(closure_id).strip_edges()] = meta.duplicate(true)

func set_pattern_xyz(closure_id: String, xyz: Vector3) -> void:
	_xyz_by_id[String(closure_id).strip_edges()] = xyz

func _meta_from_signals(signals: Dictionary, listed_row: Dictionary = {}) -> Dictionary:
	return SandboxHubBridgeScript.enrich_meta_from_signals(signals, listed_row)

func get_weight(closure_id: String) -> Dictionary:
	return _weights_by_id.get(closure_id, {}) if typeof(_weights_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {}

func get_focus_frame() -> Dictionary:
	return _focus_frame.duplicate(true)

func set_z_scale(value: float) -> void:
	if _rig == null:
		return
	_rig.set_z_scale(value)
	_stance = NavStanceScript.with_updates(_stance, {"z_scale": _rig.z_scale})
	if _z_slider:
		_z_slider.set_value_no_signal(_rig.z_scale)
	_refresh_axis_labels()
	await _refresh_occupancy_window()
	_rebuild_visuals()
	stance_changed.emit(get_stance())

func set_t_offset(value: float) -> void:
	## Passive T scrub — reveals Past/Future only; does not re-anchor.
	_stance = NavStanceScript.with_updates(_stance, {
		"t_offset": clampf(value, -1.0, 1.0),
	})
	if _t_slider:
		_t_slider.set_value_no_signal(float(_stance.get("t_offset", 0.0)))
	_refresh_axis_labels()
	_rebuild_visuals()
	stance_changed.emit(get_stance())

func set_y_stratum(value: float) -> void:
	_stance = NavStanceScript.with_updates(_stance, {"y_stratum": value})
	if _y_slider:
		_y_slider.set_value_no_signal(float(_stance.get("y_stratum", 0.0)))
	_refresh_axis_labels()
	_rebuild_visuals()
	stance_changed.emit(get_stance())

func _update_status() -> void:
	var entities: Array = _focus_frame.get("entities", []) if typeof(_focus_frame.get("entities", [])) == TYPE_ARRAY else []
	var chunk_n: int = 0
	for ent_any in entities:
		if typeof(ent_any) == TYPE_DICTIONARY and not bool(ent_any.get("is_singular", true)):
			chunk_n += 1
	var text: String = "• %d closures  ·  %d chunks  ·  %s×%s  ·  Audit %s" % [
		_weights_by_id.size(),
		chunk_n,
		_proj_h,
		_proj_v,
		"ON" if _show_gated else "OFF",
	]
	if _status_label:
		_status_label.text = text
	if _hud and _hud.has_method("set_telemetry"):
		_hud.set_telemetry(text)

func _refresh_axis_labels() -> void:
	if _rig != null and _z_label != null:
		var discrete: Dictionary = _rig.continuous_to_discrete()
		_z_label.text = "Z %.2f (%s) · grain plane %d" % [
			float(_rig.z_scale),
			str(discrete.get("pole", "")),
			int(_rig.snap_plane_index),
		]
	var t_off: float = float(_stance.get("t_offset", 0.0))
	if _t_label:
		_t_label.text = "T %.2f (%s) · Past ↔ Future" % [t_off, NavStanceScript.t_pole_label(t_off)]
	var y_off: float = float(_stance.get("y_stratum", 0.0))
	if _y_label:
		_y_label.text = "Y %.2f (%s) · Distal / Deep" % [y_off, NavStanceScript.y_pole_label(y_off)]
	var poles: Dictionary = AxisProjectionScript.pole_labels(_proj_h, _proj_v)
	if _pole_left:
		_pole_left.text = str(poles.get("h_left", ""))
	if _pole_right:
		_pole_right.text = str(poles.get("h_right", ""))
	if _pole_top:
		_pole_top.text = str(poles.get("v_top", ""))
	if _pole_bottom:
		_pole_bottom.text = str(poles.get("v_bottom", ""))
	var drawer_open: bool = false
	if _hud:
		drawer_open = bool(_hud.get("drawer_open"))
	SandboxVisualsScript.sync_reference_axis_labels(_world_root, poles, drawer_open)
	_layout_overlay_poles(drawer_open)
	var anchor_raw: String = str(_overton.get("anchor_id", "")).strip_edges()
	var anchor_meta: Dictionary = _meta_by_id.get(anchor_raw, {}) if typeof(_meta_by_id.get(anchor_raw, {})) == TYPE_DICTIONARY else {}
	var anchor_label: String = "(none)"
	if not anchor_raw.is_empty():
		anchor_label = SandboxHubBridgeScript.short_display_name(anchor_raw, anchor_meta)
	var depth_i: int = int(_overton.get("reanchor_depth", 0))
	var overton_text: String = "Window of Overton · %s · depth %d" % [anchor_label, depth_i]
	if _overton_label:
		_overton_label.text = overton_text
	var hud_overton: String = "Overton  ·  %s  ·  depth %d  ·  %s×%s" % [anchor_label, depth_i, _proj_h, _proj_v]
	if _hud and _hud.has_method("set_projection_readout"):
		_hud.set_projection_readout(_proj_h, _proj_v, _proj_preset, hud_overton)

func _on_z_slider_changed(value: float) -> void:
	await set_z_scale(value)

func _on_t_slider_changed(value: float) -> void:
	set_t_offset(value)

func _on_y_slider_changed(value: float) -> void:
	set_y_stratum(value)

func _on_focal_plane_changed(plane_idx: int, z_value: float) -> void:
	focal_plane_changed.emit(plane_idx, z_value)
	_stance = NavStanceScript.with_updates(_stance, {"z_scale": z_value})
	_refresh_axis_labels()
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
	_tension_nodes.clear()
	var weighted: Array = []
	var floor_w: float = float(_stance.get("weight_floor", 0.0))
	for cid_any in _weights_by_id.keys():
		var w_item: Dictionary = _weights_by_id[cid_any]
		var eff: Dictionary = w_item.get("effective", {}) if typeof(w_item.get("effective", {})) == TYPE_DICTIONARY else {}
		if float(eff.get("magnitude", 0.0)) < floor_w and not WindowOfOvertonScript.is_forbidden_nebula(w_item):
			continue
		weighted.append(w_item)
	_focus_frame = ChunkAggregatorScript.aggregate_focus_frame(
		weighted,
		_occupancy_cells,
		_prefix_row,
		_prefix_col,
		_show_gated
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
	# Audit Lens: render quarantined ADR 0016 closures on a clear in-frustum rim.
	if _show_gated:
		var quarantined: Array = _focus_frame.get("quarantined", []) if typeof(_focus_frame.get("quarantined", [])) == TYPE_ARRAY else []
		# Belt-and-suspenders: scan weights if aggregator left quarantined empty.
		if quarantined.is_empty():
			for cid_any in _weights_by_id.keys():
				var w_scan: Dictionary = _weights_by_id[cid_any]
				if WindowOfOvertonScript.is_forbidden_nebula(w_scan):
					quarantined.append(w_scan)
		var q_slot: int = 0
		var q_total: int = quarantined.size()
		for q_any in quarantined:
			if typeof(q_any) != TYPE_DICTIONARY:
				continue
			var q_weight: Dictionary = q_any
			var q_cid: String = str(q_weight.get("closure_id", "")).strip_edges()
			if q_cid.is_empty() or _visual_nodes.has(q_cid) or _visual_nodes.has("excluded_%s" % q_cid):
				continue
			var nebula: Node3D = _make_quarantine_node(q_cid, q_weight, q_slot, q_total)
			_node_container.add_child(nebula)
			_visual_nodes["excluded_%s" % q_cid] = nebula
			q_slot += 1
			index += 1
	# Cross-plane salience bleed for Maximum-weight closures not in focus frame.
	if _rig != null:
		for cid_any in _weights_by_id.keys():
			var cid: String = String(cid_any)
			if _visual_nodes.has(cid) or _visual_nodes.has("excluded_%s" % cid):
				continue
			var weight: Dictionary = _weights_by_id[cid]
			if WindowOfOvertonScript.is_forbidden_nebula(weight):
				continue
			var effective: Dictionary = weight.get("effective", {}) if typeof(weight.get("effective", {})) == TYPE_DICTIONARY else {}
			var mag: float = float(effective.get("magnitude", 0.0))
			if _rig.should_salience_bleed(mag, 1):
				var beacon: Node3D = _make_closure_node(cid, weight, index)
				beacon.scale = Vector3.ONE * 0.55
				_node_container.add_child(beacon)
				_visual_nodes["bleed_%s" % cid] = beacon
				index += 1
	_draw_weight_delta_ghosts()
	_draw_dual_tension_ghosts()
	if _sense and not _selected_closure_id.is_empty():
		_sense.rebuild_edge_threads(_selected_closure_id)
	_update_status()
	_apply_camera()

func _draw_weight_delta_ghosts() -> void:
	## Draw provisional→effective Weight Δ whenever W is on the planar pair.
	if _proj_h != AxisProjectionScript.AXIS_W and _proj_v != AxisProjectionScript.AXIS_W:
		return
	var idx: int = 0
	for cid_any in _weights_by_id.keys():
		var cid: String = String(cid_any)
		var weight: Dictionary = _weights_by_id[cid]
		if WindowOfOvertonScript.is_forbidden_nebula(weight):
			idx += 1
			continue
		var placement: Dictionary = _placement_for(cid)
		var values: Dictionary = AxisProjectionScript.values_from_stance_weight(_stance, weight, placement)
		var spread: Vector3 = DualGridControllerScript.closure_map_spread(cid, idx)
		var projected: Dictionary = AxisProjectionScript.project(values, _proj_h, _proj_v, spread)
		if not bool(projected.get("show_weight_delta", false)):
			idx += 1
			continue
		var from_pos: Vector3 = projected.get("provisional_position", Vector3.ZERO)
		var to_pos: Vector3 = projected.get("position", Vector3.ZERO)
		# Prefer the live node position as the effective endpoint when present.
		if _visual_nodes.has(cid):
			var live_node: Node3D = _visual_nodes[cid]
			if live_node != null and is_instance_valid(live_node):
				to_pos = live_node.position
				# Keep the non-Weight planar axis locked so the bar stays axial.
				if _proj_h == AxisProjectionScript.AXIS_W:
					from_pos.y = to_pos.y
					from_pos.z = to_pos.z
				elif _proj_v == AxisProjectionScript.AXIS_W:
					from_pos.x = to_pos.x
					from_pos.z = to_pos.z
		var parts: Array = SandboxVisualsScript.make_weight_delta_bar(from_pos, to_pos)
		for part_any in parts:
			var part: MeshInstance3D = part_any
			_node_container.add_child(part)
			_tension_nodes.append(part)
		idx += 1

func _placement_for(closure_id: String) -> Dictionary:
	var meta: Dictionary = _meta_by_id.get(closure_id, {"closure_id": closure_id}) if typeof(_meta_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {"closure_id": closure_id}
	if _lineage_by_id.has(closure_id):
		meta = meta.duplicate(true)
		meta["lineage_steps"] = _lineage_by_id[closure_id]
	var t_rows: Array = TAxisTimelineScript.place_on_t_axis(
		[meta],
		str(_stance.get("overton_anchor_id", "")),
		float(_stance.get("t_offset", 0.0))
	)
	var y_rows: Array = YAxisStratifierScript.place_on_y_axis([meta])
	var t_val: float = float(t_rows[0].get("t", 0.0)) if not t_rows.is_empty() else 0.0
	var y_val: float = float(y_rows[0].get("y", 0.0)) if not y_rows.is_empty() else 0.0
	return {
		"t": t_val,
		"y": y_val,
		"dimmed": bool(t_rows[0].get("dimmed", false)) if not t_rows.is_empty() else false,
		"quadrant": str(y_rows[0].get("quadrant", "")) if not y_rows.is_empty() else "",
	}

func _closure_map_world_pos(closure_id: String, index: int) -> Vector3:
	var placement: Dictionary = _placement_for(closure_id)
	var weight: Dictionary = get_weight(closure_id)
	var values: Dictionary = AxisProjectionScript.values_from_stance_weight(_stance, weight, placement)
	var spread: Vector3 = DualGridControllerScript.closure_map_spread(closure_id, index)
	# Extra planar separation when Weight is on-axis so orbs clear chunk discs.
	if _proj_h == AxisProjectionScript.AXIS_W or _proj_v == AxisProjectionScript.AXIS_W:
		spread *= 1.55
	var projected: Dictionary = AxisProjectionScript.project(values, _proj_h, _proj_v, spread)
	var pos: Vector3 = projected.get("position", Vector3.ZERO)
	if _proj_h == AxisProjectionScript.AXIS_W or _proj_v == AxisProjectionScript.AXIS_W:
		pos.y += 0.28
	return pos

func _pattern_xyz_world_pos(closure_id: String, index: int) -> Vector3:
	if _xyz_by_id.has(closure_id):
		return _xyz_by_id[closure_id]
	return DualGridControllerScript.fallback_pattern_xyz(closure_id, index)

func _resolved_node_position(closure_id: String, fallback_index: int) -> Vector3:
	var cm: Vector3 = _closure_map_world_pos(closure_id, fallback_index)
	var xyz: Vector3 = _pattern_xyz_world_pos(closure_id, fallback_index)
	return DualGridControllerScript.morph_position(
		cm,
		xyz,
		str(_stance.get("grid_mode", NavStanceScript.GRID_CLOSURE_MAP)),
		_morph_t
	)

func get_projection() -> Dictionary:
	return {
		"h_axis": _proj_h,
		"v_axis": _proj_v,
		"preset": _proj_preset,
		"poles": AxisProjectionScript.pole_labels(_proj_h, _proj_v),
	}

func set_projection(h_axis: String, v_axis: String, instant: bool = false) -> void:
	var pair: Dictionary = AxisProjectionScript.normalize_pair(h_axis, v_axis)
	var old_h: String = _proj_h
	var old_v: String = _proj_v
	_capture_projection_from()
	_proj_h = str(pair.get("h_axis", AxisProjectionScript.AXIS_T))
	_proj_v = str(pair.get("v_axis", AxisProjectionScript.AXIS_Y))
	_nav_proto.begin_projection_snap(old_h, old_v, _proj_h, _proj_v)
	_nav_proto.record_checkpoint(GameNavPrototypeScript.CP_EXPLORED_REGION, "Projection %s×%s" % [_proj_h, _proj_v], {"h_axis": _proj_h, "v_axis": _proj_v})
	_nav_proto.push_breadcrumb("projection", "%s×%s" % [_proj_h, _proj_v], _capture_nav_snapshot())
	_proj_preset = ""
	_capture_projection_to()
	if instant:
		_proj_blend = 1.0
		_rebuild_visuals()
	else:
		_proj_blend = 0.0
		_apply_projected_positions(0.0)
	_refresh_axis_labels()
	projection_changed.emit(_proj_h, _proj_v, _proj_preset)

func apply_projection_preset(preset_id: String, instant: bool = false) -> void:
	var pair: Dictionary = AxisProjectionScript.preset_pair(preset_id)
	var old_h: String = _proj_h
	var old_v: String = _proj_v
	_capture_projection_from()
	_proj_h = str(pair.get("h_axis", AxisProjectionScript.AXIS_T))
	_proj_v = str(pair.get("v_axis", AxisProjectionScript.AXIS_Y))
	_nav_proto.begin_projection_snap(old_h, old_v, _proj_h, _proj_v)
	_nav_proto.record_checkpoint(GameNavPrototypeScript.CP_EXPLORED_REGION, "Preset %s" % preset_id, {"h_axis": _proj_h, "v_axis": _proj_v, "preset": preset_id})
	_nav_proto.push_breadcrumb("projection", "Preset %s" % preset_id, _capture_nav_snapshot())
	_proj_preset = str(pair.get("preset", AxisProjectionScript.PRESET_MULTIPLANE))
	_capture_projection_to()
	if instant:
		_proj_blend = 1.0
		_rebuild_visuals()
	else:
		_proj_blend = 0.0
		_apply_projected_positions(0.0)
	_refresh_axis_labels()
	projection_changed.emit(_proj_h, _proj_v, _proj_preset)

func _capture_projection_from() -> void:
	_proj_from_by_id.clear()
	for key_any in _visual_nodes.keys():
		var node: Node3D = _visual_nodes[key_any]
		if node != null and is_instance_valid(node):
			_proj_from_by_id[String(key_any)] = node.position

func _capture_projection_to() -> void:
	_proj_to_by_id.clear()
	var idx: int = 0
	for cid_any in _weights_by_id.keys():
		var cid: String = String(cid_any)
		_proj_to_by_id[cid] = _resolved_node_position(cid, idx)
		idx += 1

func _apply_projected_positions(blend: float) -> void:
	for key_any in _visual_nodes.keys():
		var key: String = String(key_any)
		if key.begins_with("excluded_") or key.begins_with("bleed_") or key.begins_with("Chunk_"):
			continue
		var node: Node3D = _visual_nodes[key_any]
		if node == null or not is_instance_valid(node):
			continue
		var from_pos: Vector3 = _proj_from_by_id.get(key, node.position)
		var to_pos: Vector3 = _proj_to_by_id.get(key, node.position)
		node.position = _nav_proto.sample_snap_node_position(from_pos, to_pos, blend)

func _draw_dual_tension_ghosts() -> void:
	if str(_stance.get("grid_mode", "")) != NavStanceScript.GRID_DUAL_TENSION:
		return
	var nodes: Array = []
	var idx: int = 0
	for cid_any in _weights_by_id.keys():
		var cid: String = String(cid_any)
		var weight: Dictionary = _weights_by_id[cid]
		if WindowOfOvertonScript.is_forbidden_nebula(weight) and not _show_gated:
			idx += 1
			continue
		var effective: Dictionary = weight.get("effective", {}) if typeof(weight.get("effective", {})) == TYPE_DICTIONARY else {}
		var placement: Dictionary = _placement_for(cid)
		nodes.append({
			"closure_id": cid,
			"closure_map_pos": _closure_map_world_pos(cid, idx),
			"pattern_xyz_pos": _pattern_xyz_world_pos(cid, idx),
			"weight_magnitude": float(effective.get("magnitude", 0.0)),
			"quadrant": str(placement.get("quadrant", "")),
		})
		idx += 1
	# Primary: every singular's CM → XYZ displacement bar.
	var displacements: Array = DualGridControllerScript.displacement_vectors(nodes)
	for tension_any in displacements:
		if typeof(tension_any) != TYPE_DICTIONARY:
			continue
		_spawn_tension_parts(tension_any)
	# Secondary pairwise diagnostics when present.
	var tensions: Array = DualGridControllerScript.compute_tension_vectors(nodes)
	for pair_any in tensions:
		if typeof(pair_any) != TYPE_DICTIONARY:
			continue
		_spawn_tension_parts(pair_any)

func _spawn_tension_parts(tension: Dictionary) -> void:
	var parts: Array = SandboxVisualsScript.make_tension_bar(
		tension.get("from_pos", Vector3.ZERO),
		tension.get("ghost_to", tension.get("to_pos", Vector3.ZERO))
	)
	for part_any in parts:
		var part: MeshInstance3D = part_any
		_node_container.add_child(part)
		_tension_nodes.append(part)

func _make_entity_node(entity: Dictionary, index: int) -> Node3D:
	if bool(entity.get("is_singular", false)):
		var cid: String = str(entity.get("closure_id", ""))
		var weight: Dictionary = entity.get("weight", {}) if typeof(entity.get("weight", {})) == TYPE_DICTIONARY else get_weight(cid)
		return _make_closure_node(cid, weight, index)
	# Soften CDCP envelopes when Weight is planar so they don't dominate W×Z / T×W.
	var soft_bg: bool = (
		_proj_h == AxisProjectionScript.AXIS_W
		or _proj_v == AxisProjectionScript.AXIS_W
		or _proj_preset != AxisProjectionScript.PRESET_MULTIPLANE
	)
	var chunk_node: Node3D = SandboxVisualsScript.make_chunk_node(entity, index, soft_bg)
	if _sense and _sense.should_dim_entity(entity):
		chunk_node.modulate.a = 0.42
	return chunk_node

func _make_closure_node(closure_id: String, weight: Dictionary, index: int) -> Node3D:
	var placement: Dictionary = _placement_for(closure_id)
	var meta: Dictionary = _meta_by_id.get(closure_id, {}) if typeof(_meta_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {}
	var display_name: String = SandboxHubBridgeScript.short_display_name(closure_id, meta)
	var dimmed: bool = bool(placement.get("dimmed", false))
	if _sense and _sense.should_dim_closure(closure_id):
		dimmed = true
	return SandboxVisualsScript.make_closure_node(
		closure_id,
		weight,
		_resolved_node_position(closure_id, index),
		dimmed,
		index,
		display_name
	)

func _make_quarantine_node(closure_id: String, _weight: Dictionary, slot: int, total: int = 1) -> Node3D:
	var meta: Dictionary = _meta_by_id.get(closure_id, {}) as Dictionary if typeof(_meta_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {}
	var label_name: String = SandboxHubBridgeScript.short_display_name(closure_id, meta)
	return SandboxVisualsScript.make_quarantine_node(
		closure_id, DualGridControllerScript.quarantine_rim_position(slot, total), label_name
	)

func _set_audit_lens(pressed: bool) -> void:
	_show_gated = pressed
	_stance = NavStanceScript.with_updates(_stance, {"audit_lens": pressed})
	if _hud and _hud.has_method("set_audit_pressed"):
		_hud.set_audit_pressed(pressed)
	_rebuild_visuals()
	_update_status()
	if _selected_closure_id != "":
		_update_inspector(get_weight(_selected_closure_id))
	stance_changed.emit(get_stance())

func select_closure(closure_id: String) -> void:
	_selected_closure_id = String(closure_id).strip_edges()
	if not _selected_closure_id.is_empty():
		_nav_proto.record_checkpoint(GameNavPrototypeScript.CP_ATTRIBUTED_CLOSURE, "Inspected %s" % _selected_closure_id, {"closure_id": _selected_closure_id})
	_overton = WindowOfOvertonScript.set_preview(_overton, _selected_closure_id)
	_update_inspector(get_weight(_selected_closure_id))
	if _sense and not _selected_closure_id.is_empty():
		_sense.on_closure_selected(_selected_closure_id)
	elif _sense:
		_sense.clear_selection_panels()
	_refresh_axis_labels()

func _on_hub_connect_requested(base_url: String) -> void:
	if _sense:
		_sense.apply_hub_base_url(base_url)

## Kept for headless / proxistance unit coverage — not bound in the researcher Inspector.
func cycle_grid_mode() -> void:
	_stance = DualGridControllerScript.cycle_grid_mode(_stance)
	_morph_t = 0.0
	_refresh_axis_labels()
	_rebuild_visuals()
	stance_changed.emit(get_stance())

func toggle_y_z_oscillate() -> void:
	if _oscillating:
		_stance = ProxistanceOperatorScript.oscillate_release(_stance)
		_oscillating = false
	else:
		var toward_deep: bool = float(_stance.get("y_stratum", 0.0)) >= 0.0
		_stance = ProxistanceOperatorScript.oscillate_start(_stance, toward_deep)
		_oscillating = true
	if _rig != null:
		_rig.set_z_scale(float(_stance.get("z_scale", 0.55)))
	if _y_slider:
		_y_slider.set_value_no_signal(float(_stance.get("y_stratum", 0.0)))
	_refresh_axis_labels()
	_rebuild_visuals()
	stance_changed.emit(get_stance())

func reanchor_here_and_now() -> void:
	await SandboxProxistanceBridgeScript.run_reanchor(self)

func fetch_lineage_for_selection() -> void:
	await SandboxProxistanceBridgeScript.run_lineage(self)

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
		if _quarantine_button:
			_quarantine_button.disabled = true
		if _release_quarantine_button:
			_release_quarantine_button.disabled = true
		_refresh_magnitude_readout(0.5, 0.0)
		if _rationale_edit:
			_rationale_edit.placeholder_text = "Human ascription rationale (required)"
			_rationale_edit.text = ""
		_rationale_for_closure_id = ""
		if _sense:
			_sense.clear_selection_panels()
		return

	var w: Dictionary = weight
	var provisional: Dictionary = w.get("provisional", {}) if typeof(w.get("provisional", {})) == TYPE_DICTIONARY else {}
	var effective: Dictionary = w.get("effective", {}) if typeof(w.get("effective", {})) == TYPE_DICTIONARY else {}
	var components: Dictionary = provisional.get("components", {}) if typeof(provisional.get("components", {})) == TYPE_DICTIONARY else {}
	var visual_state: String = str(w.get("visual_state", ""))
	var cid: String = str(w.get("closure_id", "")).strip_edges()
	if cid != _rationale_for_closure_id:
		if _rationale_edit:
			_rationale_edit.text = ""
		_rationale_for_closure_id = cid
	if _selection_title:
		_selection_title.text = "%s  ·  %s" % [cid, visual_state]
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
	var target_m: float = float(effective.get("magnitude", provisional.get("magnitude", 0.0)))
	var provisional_m: float = float(provisional.get("magnitude", 0.0))
	if _magnitude_slider:
		_magnitude_slider.editable = can_override
		_magnitude_slider.set_value_no_signal(target_m)
	_refresh_magnitude_readout(target_m, target_m - provisional_m)
	if _override_button:
		_override_button.disabled = not can_override
	if _revert_button:
		_revert_button.disabled = not (can_override and bool(effective.get("has_human_override", false)))
	if _quarantine_button:
		_quarantine_button.disabled = not bool(w.get("can_quarantine", false))
	if _release_quarantine_button:
		_release_quarantine_button.disabled = not bool(w.get("can_release_quarantine", false))
	if _rationale_edit:
		if can_override:
			_rationale_edit.placeholder_text = "Human ascription rationale (required)"
		elif bool(w.get("is_human_quarantined", false)):
			_rationale_edit.placeholder_text = "Quarantined: restore to return to the active canvas."
		else:
			_rationale_edit.placeholder_text = "Hard-excluded: weight override disabled (change provenance/policy)."

func _on_magnitude_slider_changed(value: float) -> void:
	var provisional_m: float = 0.0
	if not _selected_closure_id.is_empty():
		var weight: Dictionary = get_weight(_selected_closure_id)
		var provisional: Dictionary = weight.get("provisional", {}) if typeof(weight.get("provisional", {})) == TYPE_DICTIONARY else {}
		provisional_m = float(provisional.get("magnitude", 0.0))
	_refresh_magnitude_readout(value, value - provisional_m)


func _refresh_magnitude_readout(magnitude: float, delta: float = 0.0) -> void:
	if _magnitude_readout:
		_magnitude_readout.text = SandboxVisualsScript.format_magnitude_readout(magnitude, delta)


func _layout_overlay_poles(drawer_open: bool) -> void:
	var span: float = 340.0
	if _hud and _hud.has_method("get_inspector_span"):
		span = float(_hud.call("get_inspector_span"))
	SandboxVisualsScript.layout_overlay_poles(_pole_top, _pole_right, drawer_open, span)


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
	var payload: Dictionary = WeightVectorEngineScript.build_override_payload(
		magnitude, provisional, WeightVectorEngineScript.MODE_HUMAN_OVERRIDE
	)
	await _commit_ascription(
		_selected_closure_id,
		WeightVectorEngineScript.KIND_WEIGHT_OVERRIDE,
		payload,
		rationale
	)

func _on_quarantine_pressed() -> void:
	if _selected_closure_id.is_empty():
		return
	var weight: Dictionary = get_weight(_selected_closure_id)
	if not bool(weight.get("can_quarantine", false)):
		if _status_label:
			_status_label.text = "Only admissible closures can be manually quarantined."
		return
	var rationale: String = String(_rationale_edit.text).strip_edges() if _rationale_edit else ""
	if rationale.is_empty():
		if _status_label:
			_status_label.text = "Rationale is required to quarantine."
		return
	await _commit_ascription(
		_selected_closure_id,
		WeightVectorEngineScript.KIND_QUARANTINE,
		WeightVectorEngineScript.build_quarantine_payload(WeightVectorEngineScript.MODE_HUMAN_QUARANTINE),
		rationale
	)


func _on_release_quarantine_pressed() -> void:
	if _selected_closure_id.is_empty():
		return
	var weight: Dictionary = get_weight(_selected_closure_id)
	if not bool(weight.get("can_release_quarantine", false)):
		if _status_label:
			_status_label.text = "Only human-quarantined closures can be restored."
		return
	var rationale: String = String(_rationale_edit.text).strip_edges() if _rationale_edit else ""
	if rationale.is_empty():
		rationale = "Restore from human quarantine."
	await _commit_ascription(
		_selected_closure_id,
		WeightVectorEngineScript.KIND_QUARANTINE,
		WeightVectorEngineScript.build_quarantine_payload(WeightVectorEngineScript.MODE_RELEASE_QUARANTINE),
		rationale
	)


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
		WeightVectorEngineScript.MODE_RELEASE_PROVISIONAL
	)
	var rationale: String = "Release human override; restore provisional Weight."
	await _commit_ascription(
		_selected_closure_id,
		WeightVectorEngineScript.KIND_WEIGHT_OVERRIDE,
		payload,
		rationale
	)

func _commit_ascription(
	closure_id: String,
	kind: String,
	payload: Dictionary,
	rationale: String
) -> void:
	var body := {
		"kind": kind,
		"by": {"kind": "person", "id": actor_id, "label": actor_label},
		"payload": payload,
		"rationale": rationale,
	}
	var existing_pre: Array = _ascriptions_by_id.get(closure_id, []) if typeof(_ascriptions_by_id.get(closure_id, [])) == TYPE_ARRAY else []
	var pre_edit_online: Dictionary = _capture_nav_snapshot()
	pre_edit_online["edit_closure_id"] = closure_id
	pre_edit_online["pre_edit_ascriptions"] = existing_pre.duplicate(true)
	if hub != null and hub.has_method("stfx_store_post_ascription"):
		_nav_proto.push_breadcrumb("pre_edit", "Before %s on %s" % [kind, closure_id], pre_edit_online)
		var result: Dictionary = await hub.stfx_store_post_ascription(closure_id, body)
		if not bool(result.get("ok", false)):
			if _status_label:
				_status_label.text = "Ascription failed: %s" % str(result.get("error", result.get("detail", "unknown")))
			return
		var rec: Dictionary = result.get("record", {}) if typeof(result.get("record", {})) == TYPE_DICTIONARY else {}
		override_committed.emit(closure_id, rec)
		# Refresh only the updated closure — never wipe the live canvas corpus.
		await refresh_closure_ids([closure_id])
		select_closure(closure_id)
		_nav_proto.clear_pending_edit_delta(closure_id)
		var online_w: Dictionary = get_weight(closure_id)
		var online_m: float = float((online_w.get("effective", {}) as Dictionary).get("magnitude", 0.0))
		_nav_proto.record_checkpoint(GameNavPrototypeScript.CP_COMMITTED_EDIT, "Committed %s on %s" % [kind, closure_id], {"closure_id": closure_id, "kind": kind, "effective_magnitude": online_m})
		_nav_proto.mark_current_session_attribution(closure_id, online_m, rationale, str(rec.get("ascription_id", "")))
		weight_updated.emit(closure_id, online_w)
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
	var existing: Array = _ascriptions_by_id.get(closure_id, []) if typeof(_ascriptions_by_id.get(closure_id, [])) == TYPE_ARRAY else []
	var pre_edit_snap: Dictionary = _capture_nav_snapshot()
	pre_edit_snap["edit_closure_id"] = closure_id
	pre_edit_snap["pre_edit_ascriptions"] = existing.duplicate(true)
	_nav_proto.push_breadcrumb("pre_edit", "Before %s on %s" % [kind, closure_id], pre_edit_snap)
	existing.append(local_record)
	_ascriptions_by_id[closure_id] = existing
	var signals: Dictionary = _signals_by_id.get(closure_id, {}) if typeof(_signals_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {}
	var active: Dictionary = WeightVectorEngineScript.active_weight_override_from_ascriptions(existing)
	var quarantined: bool = WeightVectorEngineScript.is_human_quarantined_from_ascriptions(existing)
	_weights_by_id[closure_id] = WeightVectorEngineScript.compute_from_signals(
		signals, {}, active, quarantined
	)
	_rebuild_visuals()
	select_closure(closure_id)
	_nav_proto.clear_pending_edit_delta(closure_id)
	var updated_w: Dictionary = get_weight(closure_id)
	var eff_m: float = float((updated_w.get("effective", {}) as Dictionary).get("magnitude", 0.0))
	_nav_proto.record_checkpoint(GameNavPrototypeScript.CP_COMMITTED_EDIT, "Committed %s on %s" % [kind, closure_id], {"closure_id": closure_id, "kind": kind, "effective_magnitude": eff_m})
	_nav_proto.mark_current_session_attribution(closure_id, eff_m, rationale, str(local_record.get("ascription_id", "")))
	override_committed.emit(closure_id, local_record)
	weight_updated.emit(closure_id, updated_w)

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
		# Folded CDCP chunks open the member drawer; Unfold steps Z intentionally.
		if not bool(entity.get("is_singular", false)) and _sense:
			_sense.select_chunk(entity)
			return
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

func get_game_nav_prototype() -> RefCounted:
	return _nav_proto

func get_camera_pose() -> Dictionary:
	return {
		"position": _camera.position if _camera else Vector3.ZERO,
		"target": _last_camera_target,
		"orbit_yaw": _orbit_yaw,
		"orbit_pitch": _orbit_pitch,
		"orbit_radius": _orbit_radius,
	}

func set_hovered_closure(closure_id: String) -> Dictionary:
	_nav_proto.set_hovered_closure(closure_id)
	return get_closure_feedback(closure_id)

func set_pending_edit_magnitude(closure_id: String, pending_magnitude: float) -> Dictionary:
	var w: Dictionary = get_weight(closure_id)
	var eff: Dictionary = w.get("effective", {}) if typeof(w.get("effective", {})) == TYPE_DICTIONARY else {}
	var current_m: float = float(eff.get("magnitude", 0.0))
	_nav_proto.set_pending_edit_delta(closure_id, pending_magnitude - current_m)
	return get_closure_feedback(closure_id)

func get_closure_feedback(closure_id: String) -> Dictionary:
	return _nav_proto.evaluate_closure_feedback(closure_id, _signals_by_id.get(closure_id, {}))

func get_epistemic_checkpoints() -> Dictionary:
	return _nav_proto.get_epistemic_checkpoints()

func pin_closure_for_comparison(closure_id: String) -> Dictionary:
	_nav_proto.pin_closure(closure_id)
	_nav_proto.record_checkpoint(GameNavPrototypeScript.CP_ATTRIBUTED_CLOSURE, "Pinned %s" % closure_id, {"closure_id": closure_id})
	return get_comparison_state()

func unpin_closure_for_comparison(closure_id: String) -> Dictionary:
	_nav_proto.unpin_closure(closure_id)
	return get_comparison_state()

func get_comparison_state() -> Dictionary:
	return _nav_proto.build_comparison_payload(_weights_by_id, _signals_by_id)

func _capture_nav_snapshot() -> Dictionary:
	return {
		"h_axis": _proj_h,
		"v_axis": _proj_v,
		"preset": _proj_preset,
		"t_offset": float(_stance.get("t_offset", 0.0)),
		"y_stratum": float(_stance.get("y_stratum", 0.0)),
		"z_scale": float(_rig.z_scale) if _rig else float(_stance.get("z_scale", 0.55)),
		"orbit_yaw": _orbit_yaw,
		"orbit_pitch": _orbit_pitch,
		"orbit_radius": _orbit_radius,
	}

func record_navigation_breadcrumb(label: String = "nav") -> Dictionary:
	return _nav_proto.push_breadcrumb("navigation", label, _capture_nav_snapshot())

func rewind_to_breadcrumb(index: int) -> Dictionary:
	var bc: Dictionary = _nav_proto.get_breadcrumb(index)
	if bc.is_empty():
		return {"ok": false, "error": "invalid_index"}
	var snap: Dictionary = bc.get("snapshot", {})
	_stance = NavStanceScript.with_updates(_stance, {
		"t_offset": float(snap.get("t_offset", 0.0)),
		"y_stratum": float(snap.get("y_stratum", 0.0)),
		"z_scale": float(snap.get("z_scale", 0.55)),
	})
	if _rig:
		_rig.set_z_scale(float(snap.get("z_scale", 0.55)), false)
	_orbit_yaw = float(snap.get("orbit_yaw", _orbit_yaw))
	_orbit_pitch = float(snap.get("orbit_pitch", _orbit_pitch))
	_orbit_radius = float(snap.get("orbit_radius", _orbit_radius))
	var edit_cid: String = str(snap.get("edit_closure_id", ""))
	if not edit_cid.is_empty() and snap.has("pre_edit_ascriptions"):
		var restored: Array = (snap.get("pre_edit_ascriptions", []) as Array).duplicate(true)
		_ascriptions_by_id[edit_cid] = restored
		var sigs: Dictionary = _signals_by_id.get(edit_cid, {})
		var active: Dictionary = WeightVectorEngineScript.active_weight_override_from_ascriptions(restored)
		var quarantined: bool = WeightVectorEngineScript.is_human_quarantined_from_ascriptions(restored)
		_weights_by_id[edit_cid] = WeightVectorEngineScript.compute_from_signals(sigs, {}, active, quarantined)
		_nav_proto.clear_pending_edit_delta(edit_cid)
	_proj_h = str(snap.get("h_axis", _proj_h))
	_proj_v = str(snap.get("v_axis", _proj_v))
	_proj_preset = str(snap.get("preset", _proj_preset))
	_proj_blend = 1.0
	_rebuild_visuals()
	_refresh_axis_labels()
	_apply_camera()
	return {"ok": true, "index": index, "kind": str(bc.get("kind", "")), "label": str(bc.get("label", ""))}

func save_session_memory(memory_path: String = "") -> Dictionary:
	var target_path: String = memory_path if not memory_path.is_empty() else GameNavPrototypeScript.DEFAULT_SESSION_MEMORY_PATH
	return _nav_proto.save_session_memory(get_projection(), target_path)

func load_session_memory(memory_path: String = "") -> Dictionary:
	var target_path: String = memory_path if not memory_path.is_empty() else GameNavPrototypeScript.DEFAULT_SESSION_MEMORY_PATH
	var res: Dictionary = _nav_proto.load_session_memory(target_path)
	if bool(res.get("ok", false)):
		var lp: Dictionary = res.get("last_projection", {})
		if typeof(lp) == TYPE_DICTIONARY and not lp.is_empty():
			var preset: String = str(lp.get("preset", ""))
			if not preset.is_empty():
				apply_projection_preset(preset, true)
			else:
				set_projection(str(lp.get("h_axis", _proj_h)), str(lp.get("v_axis", _proj_v)), true)
	return res

func _baseline_camera_target() -> Vector3:
	return Vector3(
		float(_stance.get("t_offset", 0.0)) * AxisProjectionScript.SPAN_H,
		float(_stance.get("y_stratum", 0.0)) * AxisProjectionScript.SPAN_V,
		0.0
	)

func _apply_camera() -> void:
	if _camera == null:
		return
	var target: Vector3 = _baseline_camera_target() + _nav_proto.sample_snap_camera_offset(_proj_blend)
	_last_camera_target = target
	var offset := Vector3(
		sin(_orbit_yaw) * cos(_orbit_pitch),
		sin(_orbit_pitch) * -1.0,
		cos(_orbit_yaw) * cos(_orbit_pitch)
	) * _orbit_radius
	_camera.position = target + offset + Vector3(0.0, 2.5, 0.0)
	_camera.look_at(target, Vector3.UP)
	if _hud and _hud.has_method("sync_lens_cameras"):
		_hud.sync_lens_cameras(_camera)
