extends Node
## Host-facing bridge: chunk select, relation threads, passage fetch, hub URL apply.

const SandboxSensemakingUiScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_sensemaking_ui.gd"
)
const SandboxEdgeThreadsScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_edge_threads.gd"
)
const SandboxChunkDrawerScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_chunk_drawer.gd"
)
const SandboxPassagePanelScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_passage_panel.gd"
)
const SandboxCorpusFilterScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_corpus_filter.gd"
)
const SandboxHubPopoverScript = preload(
	"res://addons/synaxes/scripts/pattern_space/sandbox_hub_popover.gd"
)

var host: Node = null
var ui: Node = null
var _edge_nodes: Array = []
var _selected_chunk: Dictionary = {}


func configure(host_control: Node, inspector_vbox: VBoxContainer) -> void:
	host = host_control
	ui = SandboxSensemakingUiScript.new()
	ui.name = "SandboxSensemakingUi"
	add_child(ui)
	ui.configure(host, inspector_vbox)
	ui.member_selected.connect(func(cid: String) -> void: host.select_closure(cid))
	ui.relation_jump_requested.connect(func(cid: String) -> void: host.select_closure(cid))
	ui.unfold_chunk_requested.connect(_on_unfold_chunk)


func clear_selection_panels() -> void:
	_selected_chunk = {}
	clear_edge_threads()
	if ui:
		ui.clear_all()


func select_chunk(entity: Dictionary) -> void:
	_selected_chunk = entity.duplicate(true)
	host._selected_closure_id = ""
	clear_edge_threads()
	if ui:
		ui.show_chunk(entity, host._weights_by_id, host._meta_by_id)
	if host._hud and host._hud.has_method("set_drawer_open"):
		host._set_inspector_drawer(true)


func on_closure_selected(closure_id: String) -> void:
	_selected_chunk = {}
	clear_edge_threads()
	var weight: Dictionary = host.get_weight(closure_id)
	var signals: Dictionary = host._signals_by_id.get(closure_id, {}) if typeof(host._signals_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {}
	var ascriptions: Array = host._ascriptions_by_id.get(closure_id, []) if typeof(host._ascriptions_by_id.get(closure_id, [])) == TYPE_ARRAY else []
	var meta: Dictionary = host._meta_by_id.get(closure_id, {}) if typeof(host._meta_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {}
	var listed: Dictionary = host._listed_by_id.get(closure_id, {}) if typeof(host._listed_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {}
	if ui:
		ui.show_closure(closure_id, weight, signals, ascriptions, meta, listed)
	rebuild_edge_threads(closure_id)
	call_deferred("_fetch_passage_async", closure_id)


func rebuild_edge_threads(closure_id: String = "") -> void:
	clear_edge_threads()
	var cid: String = closure_id if not closure_id.is_empty() else str(host._selected_closure_id)
	if cid.is_empty() or host._node_container == null:
		return
	var signals: Dictionary = host._signals_by_id.get(cid, {}) if typeof(host._signals_by_id.get(cid, {})) == TYPE_DICTIONARY else {}
	var rel: Dictionary = signals.get("relational_signals", {}) if typeof(signals.get("relational_signals", {})) == TYPE_DICTIONARY else {}
	if rel.is_empty():
		return
	var from_node: Node3D = host._visual_nodes.get(cid, null) as Node3D
	if from_node == null or not is_instance_valid(from_node):
		return
	var peer_positions: Dictionary = {}
	for peer_id_any in SandboxEdgeThreadsScript.closure_peer_ids(rel):
		var peer_id: String = str(peer_id_any)
		var peer_node: Node3D = host._visual_nodes.get(peer_id, null) as Node3D
		if peer_node != null and is_instance_valid(peer_node):
			peer_positions[peer_id] = peer_node.position
	_edge_nodes = SandboxEdgeThreadsScript.spawn_focus_threads(
		host._node_container,
		from_node.position,
		peer_positions,
		rel
	)


func clear_edge_threads() -> void:
	for node_any in _edge_nodes:
		if node_any is Node and is_instance_valid(node_any):
			node_any.queue_free()
	_edge_nodes.clear()


func filter_state() -> Dictionary:
	if host._hud and host._hud.has_method("get_corpus_filter"):
		return host._hud.get_corpus_filter()
	return SandboxCorpusFilterScript.default_state()


func should_dim_closure(closure_id: String) -> bool:
	var weight: Dictionary = host._weights_by_id.get(closure_id, {}) if typeof(host._weights_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {}
	var meta: Dictionary = host._meta_by_id.get(closure_id, {}) if typeof(host._meta_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {}
	return not SandboxCorpusFilterScript.matches_closure(
		closure_id, weight, meta, filter_state(), bool(host._show_gated)
	)


func should_dim_entity(entity: Dictionary) -> bool:
	return not SandboxCorpusFilterScript.chunk_matches(
		entity,
		host._weights_by_id,
		host._meta_by_id,
		filter_state(),
		bool(host._show_gated)
	)


func apply_hub_base_url(base_url: String) -> void:
	var url: String = SandboxHubPopoverScript.normalize_base_url(base_url)
	if host.hub == null:
		return
	host.hub.set("base_url", url)
	if host.hub.has_method("configure_from_runtime_config") == false:
		pass
	# Prefer direct assignment; runtime config may re-read later.
	if "base_url" in host.hub:
		host.hub.base_url = url


func refresh_hub_workspace_label() -> void:
	if host == null or host.hub == null or host._hud == null:
		return
	if not host.hub.has_method("_get_json") and not host.has_method("connect_and_load_hub"):
		pass
	call_deferred("_fetch_workspace_label")


func _on_unfold_chunk(entity: Dictionary) -> void:
	await host._drill_into_entity(entity)


func _fetch_passage_async(closure_id: String) -> void:
	if host == null or ui == null:
		return
	var listed: Dictionary = host._listed_by_id.get(closure_id, {}) if typeof(host._listed_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {}
	var signals: Dictionary = host._signals_by_id.get(closure_id, {}) if typeof(host._signals_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {}
	var meta: Dictionary = host._meta_by_id.get(closure_id, {}) if typeof(host._meta_by_id.get(closure_id, {})) == TYPE_DICTIONARY else {}
	var ascriptions: Array = host._ascriptions_by_id.get(closure_id, []) if typeof(host._ascriptions_by_id.get(closure_id, [])) == TYPE_ARRAY else []
	var weight: Dictionary = host.get_weight(closure_id)
	var passage: String = SandboxPassagePanelScript.passage_excerpt_from_listed(listed, meta)
	if passage.is_empty() and host.hub != null and host.hub.has_method("stfx_store_get_chunk"):
		var chunk_ids: Array = SandboxPassagePanelScript.chunk_ids_from_listed(listed, signals)
		for chunk_id_any in chunk_ids:
			var chunk_id: String = str(chunk_id_any).strip_edges()
			if chunk_id.is_empty():
				continue
			var res: Dictionary = await host.hub.stfx_store_get_chunk(chunk_id)
			if bool(res.get("ok", false)):
				passage = SandboxPassagePanelScript.extract_chunk_text(res)
				if not passage.is_empty():
					break
	if host._selected_closure_id != closure_id:
		return
	ui.show_closure(closure_id, weight, signals, ascriptions, meta, listed, passage)


func _fetch_workspace_label() -> void:
	if host == null or host.hub == null:
		return
	var base: String = str(host.hub.get("base_url")).strip_edges()
	if base.is_empty() or not host.hub.has_method("_get_json"):
		return
	var res: Dictionary = await host.hub._get_json(base.rstrip("/") + "/workspace")
	var summary: Dictionary = SandboxHubPopoverScript.workspace_summary(res)
	if host._hud and host._hud.has_method("set_hub_workspace_label"):
		host._hud.set_hub_workspace_label(str(summary.get("label", "")))
