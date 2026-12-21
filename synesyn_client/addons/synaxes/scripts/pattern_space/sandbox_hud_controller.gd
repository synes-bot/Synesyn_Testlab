extends Node
## Floating Nordic HUD for Weight Axis sandbox: top bar, progressive drawer,
## opt-in inset lens, Filter/Hub popovers (Pillars 03–04).

const SynAxesThemeScript = preload("res://scripts/synaxes_theme.gd")
const AxisProjectionScript = preload(
	"res://addons/synaxes/scripts/pattern_space/axis_projection.gd"
)
const SandboxCorpusFilterScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_corpus_filter.gd"
)
const SandboxHubPopoverScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_hub_popover.gd"
)

const INSPECTOR_WIDTH := 340.0
const INSPECTOR_MARGIN := 16.0
const INSET_CLEARANCE := 28.0
const STATUS_RESERVE := 280.0
const INSET_W := 320.0
const INSET_H := 210.0

signal preset_requested(preset_id: String)
signal projection_axes_requested(h_axis: String, v_axis: String)
signal audit_toggled(pressed: bool)
signal drawer_toggled(is_open: bool)
signal inset_toggled(is_visible: bool)
signal popout_toggled(is_open: bool)
signal hub_reload_requested()
signal hub_connect_requested(base_url: String)
signal corpus_filter_changed(filter_state: Dictionary)

var host: Control = null
var world_root: Node3D = null
var main_viewport: SubViewport = null

var drawer_open: bool = false
var inset_visible: bool = false
var popout_open: bool = false
var lens_h: String = AxisProjectionScript.AXIS_W
var lens_v: String = AxisProjectionScript.AXIS_Z
var corpus_filter: Dictionary = SandboxCorpusFilterScript.default_state()
var lens_topdown: bool = false

var _chrome: Control = null
var _top_pill: PanelContainer = null
var _status_pill: PanelContainer = null
var _bottom_strip: PanelContainer = null
var _drawer_toggle: Button = null
var _inspector_close_btn: Button = null
var _overton_label: Label = null
var _status_label: Label = null
var _h_option: OptionButton = null
var _v_option: OptionButton = null
var _audit_btn: Button = null
var _lens_btn: Button = null
var _filter_btn: Button = null
var _inset_root: PanelContainer = null
var _inset_viewport: SubViewport = null
var _inset_camera: Camera3D = null
var _inset_synced: Label = null
var _lens_view_btn: Button = null
var _popout_window: Window = null
var _popout_viewport: SubViewport = null
var _popout_camera: Camera3D = null
var _syncing_axes: bool = false
var _hub_btn: Button = null
var _toast_label: Label = null
var _toast_timer: float = 0.0
var _inspector_span: float = INSPECTOR_WIDTH
var _inspector_pane: Control = null
var _filter_popover: PanelContainer = null
var _filter_edit: LineEdit = null
var _filter_mode_btns: Dictionary = {}
var _hub_popover: PanelContainer = null
var _hub_url_edit: LineEdit = null
var _hub_workspace_label: Label = null
var _hub_base_url: String = SandboxHubPopoverScript.DEFAULT_URLS[0]


func configure(
	host_control: Control,
	world: Node3D,
	viewport: SubViewport
) -> void:
	host = host_control
	world_root = world
	main_viewport = viewport


func build_chrome() -> void:
	if host == null or _chrome != null:
		return
	_chrome = Control.new()
	_chrome.name = "FloatingHud"
	_chrome.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(_chrome)
	_build_top_bar()
	_build_filter_popover()
	_build_hub_popover()
	_build_bottom_strip()
	_build_drawer_toggle()
	_build_inset_lens()
	_ensure_inspector_header_close()
	_layout_for_drawer(false)
	# Opt-in lens: closed by default so the canvas stays open.
	set_inset_visible(false)


func apply_theme_to_control(root: Control) -> void:
	if root == null:
		return
	root.theme = SynAxesThemeScript.build_theme()


func set_drawer_open(is_open: bool, animate: bool = true) -> void:
	var changed: bool = drawer_open != is_open
	drawer_open = is_open
	if _drawer_toggle:
		_drawer_toggle.text = "Inspector"
	_ensure_inspector_header_close()
	if drawer_open:
		call_deferred("_refresh_inspector_span")
	_layout_for_drawer(drawer_open)
	if changed:
		drawer_toggled.emit(drawer_open)


func toggle_drawer() -> void:
	set_drawer_open(not drawer_open)


func set_inset_visible(is_on: bool) -> void:
	inset_visible = is_on and not SynAxesThemeScript.is_headless_runtime()
	if _inset_root:
		_inset_root.visible = inset_visible
	if _inset_viewport:
		_inset_viewport.render_target_update_mode = (
			SubViewport.UPDATE_ALWAYS if inset_visible else SubViewport.UPDATE_DISABLED
		)
	if _lens_btn:
		_lens_btn.set_pressed_no_signal(inset_visible)
		_lens_btn.text = "Lens" if not inset_visible else "Lens ·"
	_layout_for_drawer(drawer_open)
	inset_toggled.emit(inset_visible)


func set_audit_pressed(pressed: bool) -> void:
	if _audit_btn:
		_audit_btn.set_pressed_no_signal(pressed)


func set_hub_connected(is_connected: bool, base_url: String = "") -> void:
	if not base_url.strip_edges().is_empty():
		_hub_base_url = SandboxHubPopoverScript.normalize_base_url(base_url)
		if _hub_url_edit:
			_hub_url_edit.text = _hub_base_url
	if _hub_btn == null:
		return
	_hub_btn.text = "Hub ▾"
	_hub_btn.tooltip_text = (
		"Hub connection · %s" % _hub_base_url
		if is_connected
		else "Connect / configure Hub (%s)" % _hub_base_url
	)
	_layout_for_drawer(drawer_open)


func set_hub_workspace_label(text: String) -> void:
	if _hub_workspace_label:
		_hub_workspace_label.text = text if not text.strip_edges().is_empty() else "No active workspace"


func get_corpus_filter() -> Dictionary:
	return corpus_filter.duplicate(true)


func set_corpus_filter(state: Dictionary) -> void:
	corpus_filter = SandboxCorpusFilterScript.normalize_state(state)
	_sync_filter_ui()
	corpus_filter_changed.emit(corpus_filter)


func bind_inspector_pane(pane: Control) -> void:
	_inspector_pane = pane
	if _inspector_pane != null and not _inspector_pane.resized.is_connected(_refresh_inspector_span):
		_inspector_pane.resized.connect(_refresh_inspector_span)


func set_inspector_span(width_px: float) -> void:
	_inspector_span = maxf(float(width_px), INSPECTOR_WIDTH)
	_layout_for_drawer(drawer_open)


func get_inspector_span() -> float:
	return _inspector_span


func right_clearance(is_open: bool = drawer_open) -> float:
	## Keep top bar clear of the Inspector (open) or the top-right status chip (closed).
	if not is_open:
		return INSPECTOR_MARGIN + STATUS_RESERVE
	return INSPECTOR_MARGIN + _inspector_span + INSET_CLEARANCE


func _refresh_inspector_span() -> void:
	if _inspector_pane == null or not _inspector_pane.visible:
		return
	var span: float = maxf(_inspector_pane.size.x, _inspector_pane.get_combined_minimum_size().x)
	set_inspector_span(span)


func show_toast(message: String, is_error: bool = false) -> void:
	if _toast_label == null:
		return
	_toast_label.text = message
	_toast_label.visible = true
	_toast_label.add_theme_color_override(
		"font_color",
		SynAxesThemeScript.color_quarantine() if is_error else SynAxesThemeScript.color_ink_secondary()
	)
	_toast_timer = 4.5


func _process(delta: float) -> void:
	if _toast_timer <= 0.0:
		return
	_toast_timer -= delta
	if _toast_timer <= 0.0 and _toast_label:
		_toast_label.visible = false


func toggle_inset() -> void:
	set_inset_visible(not inset_visible)


func set_projection_readout(h_axis: String, v_axis: String, preset: String, overton_text: String) -> void:
	_syncing_axes = true
	lens_h = h_axis
	lens_v = v_axis
	if _h_option:
		var hi: int = AxisProjectionScript.AXES.find(h_axis)
		if hi >= 0:
			_h_option.select(hi)
	if _v_option:
		var vi: int = AxisProjectionScript.AXES.find(v_axis)
		if vi >= 0:
			_v_option.select(vi)
	_syncing_axes = false
	if _overton_label:
		_overton_label.text = overton_text
		_layout_bottom_strip()
	if _inset_synced:
		var pair_label: String = "%s × %s" % [h_axis, v_axis]
		if preset == AxisProjectionScript.PRESET_SIGNAL_SCALE:
			pair_label = "Signal × Scale (W × Z)"
		elif preset == AxisProjectionScript.PRESET_TRAJECTORY:
			pair_label = "Trajectory (T × W)"
		elif preset == AxisProjectionScript.PRESET_MULTIPLANE:
			pair_label = "Multiplane (T × Y)"
		var view_tag: String = "TOP" if lens_topdown else "FOLLOW"
		_inset_synced.text = "Lens · %s  ·  %s" % [pair_label, view_tag]


func set_telemetry(text: String) -> void:
	if _status_label:
		_status_label.text = text


func sync_lens_cameras(main_camera: Camera3D) -> void:
	if main_camera == null:
		return
	if _inset_camera and inset_visible:
		if lens_topdown:
			var look_at_pt: Vector3 = main_camera.global_position + main_camera.global_transform.basis.z * -8.0
			look_at_pt.y = 0.0
			_inset_camera.global_position = Vector3(look_at_pt.x, 16.0, look_at_pt.z)
			_inset_camera.look_at(look_at_pt, Vector3.FORWARD)
			_inset_camera.fov = 50.0
		else:
			_inset_camera.global_transform = main_camera.global_transform
			_inset_camera.fov = main_camera.fov
	if _popout_camera and is_instance_valid(_popout_camera):
		_popout_camera.global_transform = main_camera.global_transform
		_popout_camera.fov = main_camera.fov


func toggle_popout_lens() -> void:
	if SynAxesThemeScript.is_headless_runtime():
		popout_open = false
		popout_toggled.emit(false)
		return
	if popout_open:
		_close_popout()
	else:
		_open_popout()


func get_state() -> Dictionary:
	return {
		"drawer_open": drawer_open,
		"inset_visible": inset_visible,
		"popout_open": popout_open,
		"lens_h": lens_h,
		"lens_v": lens_v,
		"lens_topdown": lens_topdown,
		"filter_active": SandboxCorpusFilterScript.is_active(corpus_filter),
		"headless": SynAxesThemeScript.is_headless_runtime(),
	}


func _layout_for_drawer(is_open: bool) -> void:
	var right_pad: float = right_clearance(is_open)
	_layout_top_bar(right_pad)
	if _hub_popover and _hub_popover.visible:
		_position_hub_popover()
	if _filter_popover and _filter_popover.visible:
		_position_filter_popover()
	if _status_pill:
		_status_pill.visible = not is_open
		_status_pill.offset_left = -INSPECTOR_MARGIN - maxf(_inspector_span, 340.0)
		_status_pill.offset_right = -INSPECTOR_MARGIN
		_status_pill.offset_top = 16.0
		_status_pill.offset_bottom = 64.0
	if _drawer_toggle:
		_drawer_toggle.visible = not is_open
		_drawer_toggle.offset_left = -132.0
		_drawer_toggle.offset_right = -16.0
		_drawer_toggle.offset_top = -18.0
		_drawer_toggle.offset_bottom = 18.0
	if _inspector_close_btn and is_instance_valid(_inspector_close_btn):
		_inspector_close_btn.visible = is_open
	if _inset_root:
		_inset_root.offset_left = -right_pad - INSET_W
		_inset_root.offset_right = -right_pad
		_inset_root.offset_top = -INSPECTOR_MARGIN - INSET_H
		_inset_root.offset_bottom = -INSPECTOR_MARGIN
	_layout_bottom_strip()


func _layout_top_bar(right_pad: float) -> void:
	if _top_pill == null:
		return
	var host_w: float = host.size.x if host != null and host.size.x > 1.0 else 1440.0
	var max_right: float = host_w - right_pad - 8.0
	_top_pill.offset_left = 16.0
	_top_pill.offset_top = 16.0
	_top_pill.offset_bottom = 68.0
	_top_pill.clip_contents = true
	var content_w: float = _top_pill.get_combined_minimum_size().x
	var desired_right: float = 16.0 + maxf(content_w, 200.0)
	_top_pill.offset_right = minf(desired_right, maxf(max_right, 16.0 + 120.0))


func _layout_bottom_strip() -> void:
	if _bottom_strip == null:
		return
	_bottom_strip.anchor_left = 0.0
	_bottom_strip.anchor_right = 0.0
	_bottom_strip.anchor_top = 1.0
	_bottom_strip.anchor_bottom = 1.0
	_bottom_strip.offset_left = 16.0
	_bottom_strip.offset_bottom = -16.0
	_bottom_strip.offset_top = -56.0
	var min_w: float = _bottom_strip.get_combined_minimum_size().x
	_bottom_strip.offset_right = 16.0 + maxf(min_w, 160.0)


func _build_top_bar() -> void:
	_top_pill = PanelContainer.new()
	_top_pill.name = "TopPill"
	_top_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	_top_pill.add_theme_stylebox_override("panel", SynAxesThemeScript.make_frosted_style(14))
	_top_pill.anchor_left = 0.0
	_top_pill.anchor_top = 0.0
	_top_pill.anchor_right = 0.0
	_top_pill.anchor_bottom = 0.0
	_top_pill.offset_left = 16.0
	_top_pill.offset_top = 16.0
	_top_pill.offset_right = 720.0
	_top_pill.offset_bottom = 68.0
	_chrome.add_child(_top_pill)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_top_pill.add_child(row)
	_add_preset_btn(row, "Multiplane T×Y", AxisProjectionScript.PRESET_MULTIPLANE)
	_add_preset_btn(row, "Signal×Scale W×Z", AxisProjectionScript.PRESET_SIGNAL_SCALE)
	_add_preset_btn(row, "Trajectory T×W", AxisProjectionScript.PRESET_TRAJECTORY)
	var h_cap := Label.new()
	h_cap.text = "H"
	h_cap.add_theme_color_override("font_color", SynAxesThemeScript.color_ink_muted())
	row.add_child(h_cap)
	_h_option = OptionButton.new()
	for axis_id in AxisProjectionScript.AXES:
		_h_option.add_item(axis_id)
	_h_option.item_selected.connect(_on_h_selected)
	row.add_child(_h_option)
	var v_cap := Label.new()
	v_cap.text = "V"
	v_cap.add_theme_color_override("font_color", SynAxesThemeScript.color_ink_muted())
	row.add_child(v_cap)
	_v_option = OptionButton.new()
	for axis_id in AxisProjectionScript.AXES:
		_v_option.add_item(axis_id)
	_v_option.item_selected.connect(_on_v_selected)
	row.add_child(_v_option)
	_audit_btn = Button.new()
	_audit_btn.toggle_mode = true
	_audit_btn.text = "Audit"
	_audit_btn.toggled.connect(func(pressed: bool) -> void: audit_toggled.emit(pressed))
	row.add_child(_audit_btn)
	_filter_btn = Button.new()
	_filter_btn.name = "FilterToggle"
	_filter_btn.text = "Filter ▾"
	_filter_btn.pressed.connect(_toggle_filter_popover)
	row.add_child(_filter_btn)
	_hub_btn = Button.new()
	_hub_btn.text = "Hub ▾"
	_hub_btn.pressed.connect(_toggle_hub_popover)
	row.add_child(_hub_btn)
	_lens_btn = Button.new()
	_lens_btn.name = "LensToggle"
	_lens_btn.toggle_mode = true
	_lens_btn.text = "Lens"
	_lens_btn.tooltip_text = "Optional auxiliary lens (off by default)"
	_lens_btn.toggled.connect(func(pressed: bool) -> void: set_inset_visible(pressed))
	row.add_child(_lens_btn)

	_status_pill = PanelContainer.new()
	_status_pill.name = "StatusPill"
	_status_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	_status_pill.add_theme_stylebox_override("panel", SynAxesThemeScript.make_frosted_style(14))
	_status_pill.anchor_left = 1.0
	_status_pill.anchor_right = 1.0
	_status_pill.anchor_top = 0.0
	_status_pill.anchor_bottom = 0.0
	_chrome.add_child(_status_pill)
	_status_label = Label.new()
	_status_label.text = "• SynAxes"
	_status_label.add_theme_color_override("font_color", SynAxesThemeScript.color_ink_secondary())
	_status_pill.add_child(_status_label)

	_toast_label = Label.new()
	_toast_label.name = "HudToast"
	_toast_label.visible = false
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.anchor_left = 0.5
	_toast_label.anchor_right = 0.5
	_toast_label.anchor_top = 0.0
	_toast_label.anchor_bottom = 0.0
	_toast_label.offset_left = -280.0
	_toast_label.offset_right = 280.0
	_toast_label.offset_top = 80.0
	_toast_label.offset_bottom = 108.0
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_color_override("font_color", SynAxesThemeScript.color_ink_secondary())
	_chrome.add_child(_toast_label)
	set_process(true)


func _add_preset_btn(row: HBoxContainer, label_text: String, preset_id: String) -> void:
	var btn := Button.new()
	btn.text = label_text
	btn.pressed.connect(func() -> void: preset_requested.emit(preset_id))
	row.add_child(btn)


func _build_bottom_strip() -> void:
	_bottom_strip = PanelContainer.new()
	_bottom_strip.name = "BottomStrip"
	_bottom_strip.mouse_filter = Control.MOUSE_FILTER_STOP
	_bottom_strip.add_theme_stylebox_override("panel", SynAxesThemeScript.make_frosted_style(14))
	_chrome.add_child(_bottom_strip)
	_overton_label = Label.new()
	_overton_label.text = "Overton · (none) · depth 0"
	_overton_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_overton_label.add_theme_color_override("font_color", SynAxesThemeScript.color_ink_secondary())
	_bottom_strip.add_child(_overton_label)
	_layout_bottom_strip()


func _build_drawer_toggle() -> void:
	_drawer_toggle = Button.new()
	_drawer_toggle.name = "DrawerToggle"
	_drawer_toggle.text = "Inspector"
	_drawer_toggle.anchor_left = 1.0
	_drawer_toggle.anchor_top = 0.5
	_drawer_toggle.anchor_right = 1.0
	_drawer_toggle.anchor_bottom = 0.5
	_drawer_toggle.pressed.connect(toggle_drawer)
	_chrome.add_child(_drawer_toggle)


func _ensure_inspector_header_close() -> void:
	if host == null:
		return
	if _inspector_close_btn != null and is_instance_valid(_inspector_close_btn):
		return
	var vbox: VBoxContainer = host.find_child("InspectorVBox", true, false) as VBoxContainer
	if vbox == null:
		return
	var existing: Node = vbox.get_node_or_null("InspectorHeaderRow")
	if existing != null:
		_inspector_close_btn = existing.get_node_or_null("HideInspectorButton") as Button
		if _inspector_close_btn and not _inspector_close_btn.pressed.is_connected(toggle_drawer):
			_inspector_close_btn.pressed.connect(toggle_drawer)
		return
	var header: Label = vbox.get_node_or_null("Header") as Label
	var row := HBoxContainer.new()
	row.name = "InspectorHeaderRow"
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)
	vbox.move_child(row, 0)
	if header != null:
		header.reparent(row)
		header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_close_btn = Button.new()
	_inspector_close_btn.name = "HideInspectorButton"
	_inspector_close_btn.text = "Hide"
	_inspector_close_btn.focus_mode = Control.FOCUS_NONE
	_inspector_close_btn.pressed.connect(toggle_drawer)
	row.add_child(_inspector_close_btn)


func _build_inset_lens() -> void:
	_inset_root = PanelContainer.new()
	_inset_root.name = "LiveInsetLens"
	_inset_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_inset_root.add_theme_stylebox_override("panel", SynAxesThemeScript.make_frosted_style(12))
	_inset_root.anchor_left = 1.0
	_inset_root.anchor_top = 1.0
	_inset_root.anchor_right = 1.0
	_inset_root.anchor_bottom = 1.0
	_inset_root.custom_minimum_size = Vector2(INSET_W, INSET_H)
	_inset_root.visible = false
	_chrome.add_child(_inset_root)
	var col := VBoxContainer.new()
	_inset_root.add_child(col)
	var header := HBoxContainer.new()
	col.add_child(header)
	_inset_synced = Label.new()
	_inset_synced.text = "Lens · Follow"
	_inset_synced.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inset_synced.add_theme_color_override("font_color", SynAxesThemeScript.color_ink_secondary())
	_inset_synced.clip_text = true
	header.add_child(_inset_synced)
	_lens_view_btn = Button.new()
	_lens_view_btn.text = "Top"
	_lens_view_btn.tooltip_text = "Toggle follow camera vs top-down overview"
	_lens_view_btn.pressed.connect(_toggle_lens_view)
	header.add_child(_lens_view_btn)
	var pop_btn := Button.new()
	pop_btn.text = "Pop Out"
	pop_btn.custom_minimum_size = Vector2(84, 0)
	pop_btn.pressed.connect(toggle_popout_lens)
	header.add_child(pop_btn)
	var hide_btn := Button.new()
	hide_btn.text = "Hide"
	hide_btn.pressed.connect(func() -> void: set_inset_visible(false))
	header.add_child(hide_btn)
	if SynAxesThemeScript.is_headless_runtime():
		_inset_root.visible = false
		inset_visible = false
		return
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.custom_minimum_size = Vector2(INSET_W - 24.0, INSET_H - 56.0)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(holder)
	_inset_viewport = SubViewport.new()
	_inset_viewport.size = Vector2i(int(INSET_W - 24.0), int(INSET_H - 56.0))
	_inset_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_inset_viewport.transparent_bg = false
	holder.add_child(_inset_viewport)
	_share_world_into(_inset_viewport)
	_inset_camera = Camera3D.new()
	_inset_camera.current = true
	_inset_camera.fov = 45.0
	_inset_viewport.add_child(_inset_camera)


func _toggle_lens_view() -> void:
	lens_topdown = not lens_topdown
	if _lens_view_btn:
		_lens_view_btn.text = "Follow" if lens_topdown else "Top"
	if _inset_synced:
		var base: String = _inset_synced.text
		# Refresh tag via projection readout path next frame; set immediately too.
		var tag: String = "TOP" if lens_topdown else "FOLLOW"
		if base.find("·") >= 0:
			_inset_synced.text = base.get_slice("·", 0).strip_edges() + " · " + tag


func _share_world_into(target_viewport: SubViewport) -> void:
	if target_viewport == null or main_viewport == null:
		return
	target_viewport.world_3d = main_viewport.world_3d


func _open_popout() -> void:
	if SynAxesThemeScript.is_headless_runtime():
		return
	if _popout_window != null and is_instance_valid(_popout_window):
		_popout_window.show()
		popout_open = true
		popout_toggled.emit(true)
		return
	_popout_window = Window.new()
	_popout_window.title = "Lens"
	_popout_window.size = Vector2i(520, 380)
	_popout_window.min_size = Vector2i(360, 260)
	_popout_window.close_requested.connect(_close_popout)
	host.add_child(_popout_window)
	var root := PanelContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_stylebox_override("panel", SynAxesThemeScript.make_frosted_style(12))
	_popout_window.add_child(root)
	var col := VBoxContainer.new()
	root.add_child(col)
	var header := Label.new()
	header.text = "Lens  ·  SYNCED"
	header.add_theme_color_override("font_color", SynAxesThemeScript.color_ink_primary())
	col.add_child(header)
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(holder)
	_popout_viewport = SubViewport.new()
	_popout_viewport.size = Vector2i(500, 320)
	_popout_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(_popout_viewport)
	_share_world_into(_popout_viewport)
	_popout_camera = Camera3D.new()
	_popout_camera.current = true
	_popout_camera.fov = 45.0
	_popout_viewport.add_child(_popout_camera)
	_popout_window.popup_centered()
	popout_open = true
	popout_toggled.emit(true)


func _close_popout() -> void:
	popout_open = false
	if _popout_window != null and is_instance_valid(_popout_window):
		_popout_window.hide()
		_popout_window.queue_free()
	_popout_window = null
	_popout_viewport = null
	_popout_camera = null
	popout_toggled.emit(false)


func _on_h_selected(idx: int) -> void:
	if _syncing_axes:
		return
	var h: String = AxisProjectionScript.AXES[idx] if idx >= 0 and idx < AxisProjectionScript.AXES.size() else AxisProjectionScript.AXIS_T
	projection_axes_requested.emit(h, lens_v)


func _on_v_selected(idx: int) -> void:
	if _syncing_axes:
		return
	var v: String = AxisProjectionScript.AXES[idx] if idx >= 0 and idx < AxisProjectionScript.AXES.size() else AxisProjectionScript.AXIS_Y
	projection_axes_requested.emit(lens_h, v)


func _build_filter_popover() -> void:
	_filter_popover = PanelContainer.new()
	_filter_popover.name = "CorpusFilterPopover"
	_filter_popover.visible = false
	_filter_popover.mouse_filter = Control.MOUSE_FILTER_STOP
	_filter_popover.add_theme_stylebox_override("panel", SynAxesThemeScript.make_frosted_style(12))
	_filter_popover.anchor_left = 0.0
	_filter_popover.anchor_right = 0.0
	_filter_popover.anchor_top = 0.0
	_filter_popover.anchor_bottom = 0.0
	_chrome.add_child(_filter_popover)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_filter_popover.add_child(col)
	var title := Label.new()
	title.text = "Corpus Filter"
	title.add_theme_color_override("font_color", SynAxesThemeScript.color_ink_primary())
	col.add_child(title)
	_filter_edit = LineEdit.new()
	_filter_edit.placeholder_text = "Search title or id"
	_filter_edit.custom_minimum_size = Vector2(240, 0)
	_filter_edit.text_changed.connect(_on_filter_query_changed)
	col.add_child(_filter_edit)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 6)
	col.add_child(modes)
	for mode_id in [
		SandboxCorpusFilterScript.MODE_ALL,
		SandboxCorpusFilterScript.MODE_OVERRIDDEN,
		SandboxCorpusFilterScript.MODE_EXCLUDED,
	]:
		var btn := Button.new()
		btn.toggle_mode = true
		btn.text = mode_id.capitalize() if mode_id != "all" else "All"
		btn.set_meta("filter_mode", mode_id)
		btn.pressed.connect(_on_filter_mode_pressed.bind(mode_id))
		_filter_mode_btns[mode_id] = btn
		modes.add_child(btn)
	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(func() -> void: _filter_popover.visible = false)
	col.add_child(close_btn)
	_sync_filter_ui()


func _toggle_filter_popover() -> void:
	if _filter_popover == null:
		return
	_filter_popover.visible = not _filter_popover.visible
	if _filter_popover.visible:
		if _hub_popover:
			_hub_popover.visible = false
		_position_filter_popover()
		if _filter_edit:
			_filter_edit.grab_focus()


func _position_filter_popover() -> void:
	if _filter_popover == null or _top_pill == null:
		return
	_filter_popover.offset_left = maxf(_top_pill.offset_right - 280.0, 16.0)
	_filter_popover.offset_top = 76.0
	_filter_popover.offset_right = _filter_popover.offset_left + 280.0
	_filter_popover.offset_bottom = 230.0


func _sync_filter_ui() -> void:
	var mode_id: String = str(corpus_filter.get("mode", SandboxCorpusFilterScript.MODE_ALL))
	if _filter_edit and _filter_edit.text != str(corpus_filter.get("query", "")):
		_filter_edit.text = str(corpus_filter.get("query", ""))
	for key in _filter_mode_btns.keys():
		var btn: Button = _filter_mode_btns[key]
		btn.set_pressed_no_signal(str(key) == mode_id)
	if _filter_btn:
		var active: bool = SandboxCorpusFilterScript.is_active(corpus_filter)
		_filter_btn.text = "Filter ·" if active else "Filter ▾"
		_filter_btn.tooltip_text = (
			"Filter active" if active else "Filter corpus by title, id, or weight state"
		)


func _on_filter_query_changed(new_text: String) -> void:
	corpus_filter["query"] = new_text.strip_edges()
	_sync_filter_ui()
	corpus_filter_changed.emit(SandboxCorpusFilterScript.normalize_state(corpus_filter))


func _on_filter_mode_pressed(mode_id: String) -> void:
	corpus_filter["mode"] = mode_id
	_sync_filter_ui()
	corpus_filter_changed.emit(SandboxCorpusFilterScript.normalize_state(corpus_filter))


func _build_hub_popover() -> void:
	_hub_popover = PanelContainer.new()
	_hub_popover.name = "HubConnectionPopover"
	_hub_popover.visible = false
	_hub_popover.mouse_filter = Control.MOUSE_FILTER_STOP
	_hub_popover.add_theme_stylebox_override("panel", SynAxesThemeScript.make_frosted_style(12))
	_hub_popover.anchor_left = 0.0
	_hub_popover.anchor_right = 0.0
	_hub_popover.anchor_top = 0.0
	_hub_popover.anchor_bottom = 0.0
	_chrome.add_child(_hub_popover)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_hub_popover.add_child(col)
	var title := Label.new()
	title.text = "Hub Connection"
	title.add_theme_color_override("font_color", SynAxesThemeScript.color_ink_primary())
	col.add_child(title)
	_hub_url_edit = LineEdit.new()
	_hub_url_edit.placeholder_text = "http://127.0.0.1:17777"
	_hub_url_edit.text = _hub_base_url
	_hub_url_edit.custom_minimum_size = Vector2(260, 0)
	col.add_child(_hub_url_edit)
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 6)
	col.add_child(presets)
	for url in SandboxHubPopoverScript.DEFAULT_URLS:
		var pbtn := Button.new()
		pbtn.text = url.replace("http://127.0.0.1:", ":")
		pbtn.pressed.connect(func() -> void: _hub_url_edit.text = url)
		presets.add_child(pbtn)
	_hub_workspace_label = Label.new()
	_hub_workspace_label.text = "No active workspace"
	_hub_workspace_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hub_workspace_label.add_theme_color_override("font_color", SynAxesThemeScript.color_ink_secondary())
	col.add_child(_hub_workspace_label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	col.add_child(actions)
	var connect_btn := Button.new()
	connect_btn.text = "Connect / Reload"
	connect_btn.pressed.connect(_on_hub_popover_connect)
	actions.add_child(connect_btn)
	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(func() -> void: _hub_popover.visible = false)
	actions.add_child(close_btn)


func _toggle_hub_popover() -> void:
	if _hub_popover == null:
		return
	_hub_popover.visible = not _hub_popover.visible
	if _hub_popover.visible:
		if _filter_popover:
			_filter_popover.visible = false
		if _hub_url_edit:
			_hub_url_edit.text = _hub_base_url
		_position_hub_popover()


func _position_hub_popover() -> void:
	if _hub_popover == null or _top_pill == null:
		return
	_hub_popover.offset_left = maxf(_top_pill.offset_right - 320.0, 16.0)
	_hub_popover.offset_top = 76.0
	_hub_popover.offset_right = _hub_popover.offset_left + 320.0
	_hub_popover.offset_bottom = 250.0


func _on_hub_popover_connect() -> void:
	var url: String = SandboxHubPopoverScript.normalize_base_url(
		_hub_url_edit.text if _hub_url_edit else _hub_base_url
	)
	_hub_base_url = url
	if _hub_popover:
		_hub_popover.visible = false
	hub_connect_requested.emit(url)
	hub_reload_requested.emit()
