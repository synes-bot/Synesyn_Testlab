extends Node
## Dynamic Inspector sections: Chunk Members, Relations, Passage & Provenance.

const SynAxesThemeScript = preload("res://scripts/synaxes_theme.gd")
const SandboxChunkDrawerScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_chunk_drawer.gd"
)
const SandboxEdgeThreadsScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_edge_threads.gd"
)
const SandboxPassagePanelScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_passage_panel.gd"
)
const SandboxHubBridgeScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_hub_bridge.gd"
)

signal member_selected(closure_id: String)
signal unfold_chunk_requested(entity: Dictionary)
signal relation_jump_requested(closure_id: String)

var host: Node = null
var _vbox: VBoxContainer = null
var _chunk_section: VBoxContainer = null
var _chunk_list: VBoxContainer = null
var _chunk_title: Label = null
var _unfold_btn: Button = null
var _rel_section: VBoxContainer = null
var _rel_list: VBoxContainer = null
var _passage_section: VBoxContainer = null
var _passage_body: Label = null
var _provenance_body: Label = null
var _ascription_body: Label = null
var _passage_toggle: Button = null
var _passage_open: bool = true
var _selected_chunk: Dictionary = {}


func configure(host_control: Node, inspector_vbox: VBoxContainer) -> void:
	host = host_control
	_vbox = inspector_vbox
	if _vbox == null or _chunk_section != null:
		return
	_chunk_section = _make_section("Chunk Members")
	_chunk_title = _chunk_section.get_node("Header") as Label
	_chunk_list = VBoxContainer.new()
	_chunk_list.name = "ChunkMemberList"
	_chunk_list.add_theme_constant_override("separation", 4)
	_chunk_section.add_child(_chunk_list)
	_unfold_btn = Button.new()
	_unfold_btn.text = "Unfold Chunk"
	_unfold_btn.pressed.connect(_on_unfold_pressed)
	_chunk_section.add_child(_unfold_btn)
	_vbox.add_child(_chunk_section)

	_rel_section = _make_section("Relations")
	_rel_list = VBoxContainer.new()
	_rel_list.name = "RelationJumpList"
	_rel_list.add_theme_constant_override("separation", 4)
	_rel_section.add_child(_rel_list)
	_vbox.add_child(_rel_section)

	_passage_section = _make_section("Passage & Provenance")
	_passage_toggle = Button.new()
	_passage_toggle.text = "Collapse"
	_passage_toggle.pressed.connect(_toggle_passage)
	_passage_section.add_child(_passage_toggle)
	_passage_body = _make_body_label()
	_passage_section.add_child(_passage_body)
	_provenance_body = _make_body_label()
	_passage_section.add_child(_provenance_body)
	_ascription_body = _make_body_label()
	_passage_section.add_child(_ascription_body)
	_vbox.add_child(_passage_section)
	clear_all()


func clear_all() -> void:
	_selected_chunk = {}
	if _chunk_section:
		_chunk_section.visible = false
	if _rel_section:
		_rel_section.visible = false
	_clear_children(_chunk_list)
	_clear_children(_rel_list)
	if _passage_body:
		_passage_body.text = "Select a closure to inspect passage and provenance."
	if _provenance_body:
		_provenance_body.text = ""
	if _ascription_body:
		_ascription_body.text = ""


func show_chunk(entity: Dictionary, weights_by_id: Dictionary, meta_by_id: Dictionary) -> void:
	_selected_chunk = entity.duplicate(true)
	if _chunk_section == null:
		return
	_chunk_section.visible = true
	if _rel_section:
		_rel_section.visible = false
	_clear_children(_chunk_list)
	if _chunk_title:
		_chunk_title.text = SandboxChunkDrawerScript.summary_label(entity)
	var rows: Array = SandboxChunkDrawerScript.member_rows(entity, weights_by_id, meta_by_id)
	for row_any in rows:
		var row: Dictionary = row_any
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%s · M %.2f" % [str(row.get("title", "")), float(row.get("magnitude", 0.0))]
		var cid: String = str(row.get("closure_id", ""))
		btn.pressed.connect(func() -> void: member_selected.emit(cid))
		_chunk_list.add_child(btn)
	if _unfold_btn:
		_unfold_btn.disabled = rows.is_empty()
	if _passage_body:
		_passage_body.text = "Chunk selected — unfold or pick a member to inspect passage."
	if _provenance_body:
		_provenance_body.text = ""
	if _ascription_body:
		_ascription_body.text = ""


func show_closure(
	closure_id: String,
	weight: Dictionary,
	signals: Dictionary,
	ascriptions: Array,
	meta: Dictionary,
	listed_row: Dictionary = {},
	passage_text: String = ""
) -> void:
	_selected_chunk = {}
	if _chunk_section:
		_chunk_section.visible = false
	_clear_children(_chunk_list)
	_populate_relations(signals)
	var passage: String = passage_text.strip_edges()
	if passage.is_empty():
		passage = SandboxPassagePanelScript.passage_excerpt_from_listed(listed_row, meta)
	if passage.is_empty():
		passage = SandboxPassagePanelScript.offline_passage_fallback(closure_id, meta)
	if _passage_body:
		_passage_body.text = passage
	if _provenance_body:
		_provenance_body.text = "Provenance\n" + "\n".join(
			SandboxPassagePanelScript.provenance_lines(signals, listed_row)
		)
	if _ascription_body:
		_ascription_body.text = "Ascriptions\n" + "\n".join(
			SandboxPassagePanelScript.ascription_history_lines(ascriptions)
		)
	if _passage_section:
		_passage_section.visible = true
		_apply_passage_visibility()


func _populate_relations(signals: Dictionary) -> void:
	_clear_children(_rel_list)
	var rel: Dictionary = {}
	if typeof(signals.get("relational_signals", null)) == TYPE_DICTIONARY:
		rel = signals["relational_signals"]
	var rows: Array = SandboxEdgeThreadsScript.neighbor_jump_rows(rel)
	if _rel_section:
		_rel_section.visible = not rows.is_empty()
	for row_any in rows:
		var row: Dictionary = row_any
		var peer_id: String = str(row.get("peer_id", ""))
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var title: String = SandboxHubBridgeScript.short_display_name(peer_id, {})
		btn.text = "%s  %s" % [str(row.get("label", "")), title]
		btn.pressed.connect(func() -> void: relation_jump_requested.emit(peer_id))
		_rel_list.add_child(btn)


func _on_unfold_pressed() -> void:
	if _selected_chunk.is_empty():
		return
	unfold_chunk_requested.emit(_selected_chunk)


func _toggle_passage() -> void:
	_passage_open = not _passage_open
	_apply_passage_visibility()


func _apply_passage_visibility() -> void:
	if _passage_toggle:
		_passage_toggle.text = "Collapse" if _passage_open else "Expand"
	if _passage_body:
		_passage_body.visible = _passage_open
	if _provenance_body:
		_provenance_body.visible = _passage_open
	if _ascription_body:
		_ascription_body.visible = _passage_open


func _make_section(header_text: String) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.visible = false
	section.add_theme_constant_override("separation", 6)
	var header := Label.new()
	header.name = "Header"
	header.text = header_text
	header.add_theme_color_override("font_color", SynAxesThemeScript.color_ink_primary())
	section.add_child(header)
	return section


func _make_body_label() -> Label:
	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override("font_color", SynAxesThemeScript.color_ink_secondary())
	return body


func _clear_children(node: Node) -> void:
	if node == null:
		return
	for child in node.get_children():
		child.queue_free()
