@tool
extends RefCounted
## Shared 3D node builders / materials for the four-axis sandbox (ADR 0035–0038).
## Nordic/Swiss satin matte-glass orbs on a daylight mist canvas.

class_name SandboxVisuals

const WeightVectorEngineScript = preload(
	"res://addons/synaxes/scripts/pattern_space/weight_vector_engine.gd"
)
const SynAxesThemeScript = preload("res://scripts/synaxes_theme.gd")


static func dominant_color(dominant: String) -> Color:
	match dominant:
		WeightVectorEngineScript.FACTOR_PROVENANCE:
			return SynAxesThemeScript.color_provenance()
		WeightVectorEngineScript.FACTOR_ADMISSIBILITY:
			return SynAxesThemeScript.color_admissibility()
		WeightVectorEngineScript.FACTOR_RELATIONAL:
			return SynAxesThemeScript.color_relational()
		_:
			return SynAxesThemeScript.color_ink_secondary()


static func body_material(visual_state: String, magnitude: float, dominant: String) -> StandardMaterial3D:
	## Satin matte-glass orb: high roughness, soft inner translucency, no harsh specular.
	var material := StandardMaterial3D.new()
	if visual_state == WeightVectorEngineScript.VISUAL_HARD_EXCLUDED:
		material.albedo_color = Color(
			SynAxesThemeScript.color_quarantine().r,
			SynAxesThemeScript.color_quarantine().g,
			SynAxesThemeScript.color_quarantine().b,
			0.78
		)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.roughness = 0.72
		material.metallic = 0.05
		material.emission_enabled = true
		material.emission = SynAxesThemeScript.color_quarantine()
		material.emission_energy = 0.35
		material.render_priority = 1
		return material
	var base: Color = dominant_color(dominant)
	if visual_state == WeightVectorEngineScript.VISUAL_HUMAN_ASCRIBED:
		base = SynAxesThemeScript.color_override()
	base.a = 0.88
	material.albedo_color = base.lightened(0.06 * (1.0 - magnitude))
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = lerpf(0.7, 0.55, clampf(magnitude, 0.0, 1.0))
	material.metallic = 0.08
	material.emission_enabled = true
	material.emission = base
	material.emission_energy = 0.18 + magnitude * 0.35
	material.render_priority = 2
	return material


static func halo_material(visual_state: String, dominant: String, override_delta: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	var tint: Color = dominant_color(dominant)
	if visual_state == WeightVectorEngineScript.VISUAL_HARD_EXCLUDED:
		material.albedo_color = Color(
			SynAxesThemeScript.color_graphite().r,
			SynAxesThemeScript.color_graphite().g,
			SynAxesThemeScript.color_graphite().b,
			0.55
		)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.roughness = 0.85
		return material
	if visual_state == WeightVectorEngineScript.VISUAL_HUMAN_ASCRIBED:
		var amber: Color = SynAxesThemeScript.color_override()
		amber.a = 0.92
		if override_delta < 0.0:
			amber = amber.darkened(0.12)
		material.albedo_color = amber
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.emission_enabled = true
		material.emission = amber
		material.emission_energy = 0.55
		material.roughness = 0.6
		material.render_priority = 2
		return material
	tint.a = 0.42
	material.albedo_color = tint
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.75
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy = 0.15
	return material


static func make_chunk_node(
	entity: Dictionary,
	index: int,
	soft_background: bool = false
) -> Node3D:
	## CDCP manifold envelopes sit behind singulars (−Z) and never occlude them.
	var root := Node3D.new()
	root.name = "Chunk_%d" % index
	var angle: float = float(index) * 0.85
	var radius: float = 2.15 + float(index % 4) * 0.48
	# Camera sits at +Z — push discs behind the singular plane so orbs stay readable.
	var depth_behind: float = -(1.35 + float(index % 3) * 0.4)
	root.position = Vector3(cos(angle) * radius, 0.04, depth_behind + sin(angle) * radius * 0.22)
	var mag: float = float(entity.get("effective_magnitude", 0.4))
	var member_count: int = int(entity.get("member_count", entity.get("count", 2)))
	var envelope_r: float = 0.38 + mag * 0.32 + float(mini(member_count, 8)) * 0.035
	if soft_background:
		envelope_r *= 0.88
	var env_alpha: float = 0.11 if soft_background else 0.18
	var envelope := MeshInstance3D.new()
	envelope.name = "ClusterEnvelope"
	var sphere := SphereMesh.new()
	sphere.radius = envelope_r
	sphere.height = envelope_r * 2.0
	envelope.mesh = sphere
	# Soft flat disc — keep Y thin so singulars clear above the halo.
	envelope.scale = Vector3(1.0, 0.14 if soft_background else 0.22, 1.0)
	var env_mat := StandardMaterial3D.new()
	var indigo := SynAxesThemeScript.color_provenance()
	env_mat.albedo_color = Color(indigo.r, indigo.g, indigo.b, env_alpha)
	env_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	env_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	env_mat.render_priority = -2
	env_mat.emission_enabled = true
	env_mat.emission = indigo
	env_mat.emission_energy = 0.06 + mag * 0.12
	env_mat.roughness = 0.85
	envelope.material_override = env_mat
	root.add_child(envelope)
	var ring := MeshInstance3D.new()
	ring.name = "ClusterRing"
	var ring_mesh := SphereMesh.new()
	ring_mesh.radius = envelope_r + 0.1
	ring_mesh.height = ring_mesh.radius * 2.0
	ring.mesh = ring_mesh
	ring.scale = Vector3(1.0, 0.08 if soft_background else 0.12, 1.0)
	var ring_mat := StandardMaterial3D.new()
	var tick := SynAxesThemeScript.color_grid_tick()
	ring_mat.albedo_color = Color(tick.r, tick.g, tick.b, 0.4 if soft_background else 0.65)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ring_mat.render_priority = -2
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = ring_mat
	root.add_child(ring)
	var label := Label3D.new()
	label.text = str(entity.get("badge", "chunk"))
	label.pixel_size = 0.01
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0.0, envelope_r * envelope.scale.y + 0.42, 0.05)
	label.render_priority = 1
	SynAxesThemeScript.style_label3d_chunk(label)
	root.add_child(label)
	var pick := StaticBody3D.new()
	pick.name = "PickBody"
	pick.collision_layer = 1
	pick.input_ray_pickable = true
	var shape := CollisionShape3D.new()
	var sphere_shape := SphereShape3D.new()
	sphere_shape.radius = envelope_r
	shape.shape = sphere_shape
	pick.add_child(shape)
	pick.set_meta("entity", entity)
	pick.set_meta("closure_id", "")
	root.add_child(pick)
	return root


static func make_closure_node(
	closure_id: String,
	weight: Dictionary,
	node_position: Vector3,
	dimmed: bool = false,
	label_slot: int = 0,
	display_name: String = ""
) -> Node3D:
	var root := Node3D.new()
	root.name = "Closure_%s" % closure_id
	root.position = node_position
	var effective: Dictionary = weight.get("effective", {}) if typeof(weight.get("effective", {})) == TYPE_DICTIONARY else {}
	## Displayed M must stay true; dimming only affects visual scale/alpha/emission.
	var display_magnitude: float = float(effective.get("magnitude", 0.0))
	var visual_magnitude: float = display_magnitude * (0.45 if dimmed else 1.0)
	var visual_state: String = str(weight.get("visual_state", WeightVectorEngineScript.VISUAL_PROVISIONAL))
	var provisional: Dictionary = weight.get("provisional", {}) if typeof(weight.get("provisional", {})) == TYPE_DICTIONARY else {}
	var dominant: String = str(provisional.get("dominant_factor", WeightVectorEngineScript.FACTOR_NONE))
	var label_name: String = String(display_name).strip_edges()
	if label_name.is_empty():
		label_name = closure_id
	label_name = truncate_canvas_title(label_name, 34)

	var body := MeshInstance3D.new()
	body.name = "Body"
	var sphere := SphereMesh.new()
	# Slightly bolder orb scale so singulars read clearly above soft chunk discs.
	sphere.radius = 0.32 + visual_magnitude * 0.5
	sphere.height = sphere.radius * 2.0
	body.mesh = sphere
	body.material_override = body_material(visual_state, visual_magnitude, dominant)
	root.add_child(body)

	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	var ring := SphereMesh.new()
	var halo_pad: float = 0.28 if visual_state == WeightVectorEngineScript.VISUAL_HUMAN_ASCRIBED else 0.16
	ring.radius = sphere.radius + halo_pad
	ring.height = ring.radius * 2.0
	halo.mesh = ring
	halo.scale = Vector3(1.0, 0.22 if visual_state == WeightVectorEngineScript.VISUAL_HUMAN_ASCRIBED else 0.18, 1.0)
	halo.material_override = halo_material(visual_state, dominant, float(effective.get("override_delta", 0.0)))
	root.add_child(halo)

	# Crisp concentric focal ring for human-ascribed / selected emphasis.
	if visual_state == WeightVectorEngineScript.VISUAL_HUMAN_ASCRIBED:
		var focal := MeshInstance3D.new()
		focal.name = "FocalRing"
		var focal_mesh := TorusMesh.new()
		focal_mesh.inner_radius = sphere.radius + 0.12
		focal_mesh.outer_radius = sphere.radius + 0.16
		focal.mesh = focal_mesh
		focal.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		var focal_mat := StandardMaterial3D.new()
		focal_mat.albedo_color = SynAxesThemeScript.color_override()
		focal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		focal_mat.render_priority = 2
		focal.material_override = focal_mat
		root.add_child(focal)

	var label := Label3D.new()
	label.name = "Label"
	var delta: float = float(effective.get("override_delta", 0.0))
	if visual_state == WeightVectorEngineScript.VISUAL_HUMAN_ASCRIBED and absf(delta) > 0.01:
		label.text = "%s\nM %.2f · Δ %+.2f" % [label_name, display_magnitude, delta]
	else:
		label.text = "%s\nM %.2f" % [label_name, display_magnitude]
	label.pixel_size = 0.01
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	SynAxesThemeScript.style_label3d_ink(label, true)
	if dimmed:
		label.modulate.a = 0.72
	# Fan labels outward so dense clusters stay legible (title + M on separate lines).
	var label_lift: float = sphere.radius + 0.62 + float(label_slot % 6) * 0.38
	var label_x: float = float((label_slot % 5) - 2) * 0.55
	var label_z: float = float((label_slot % 4) - 1.5) * 0.18
	label.position = Vector3(label_x, label_lift, label_z)
	root.add_child(label)

	# Subtle drop line to the architectural floor grid.
	var drop := MeshInstance3D.new()
	drop.name = "DropLine"
	var drop_mesh := BoxMesh.new()
	var drop_len: float = maxf(node_position.y + 0.02, 0.05)
	drop_mesh.size = Vector3(0.012, drop_len, 0.012)
	drop.mesh = drop_mesh
	drop.position = Vector3(0.0, -drop_len * 0.5, 0.0)
	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(
		SynAxesThemeScript.color_grid_tick().r,
		SynAxesThemeScript.color_grid_tick().g,
		SynAxesThemeScript.color_grid_tick().b,
		0.45
	)
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material_override = drop_mat
	root.add_child(drop)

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


static func make_quarantine_node(
	closure_id: String,
	node_position: Vector3,
	display_name: String = ""
) -> Node3D:
	## Unmistakable vermilion nebula + charcoal-vermilion ring for Audit Lens.
	var root := Node3D.new()
	root.name = "Excluded_%s" % closure_id
	root.position = node_position
	var body := MeshInstance3D.new()
	body.name = "NebulaBody"
	var sphere := SphereMesh.new()
	sphere.radius = 0.72
	sphere.height = 1.44
	body.mesh = sphere
	body.material_override = body_material(WeightVectorEngineScript.VISUAL_HARD_EXCLUDED, 0.2, "")
	root.add_child(body)
	var ring := MeshInstance3D.new()
	ring.name = "NebulaRing"
	var ring_mesh := SphereMesh.new()
	ring_mesh.radius = 1.05
	ring_mesh.height = 2.1
	ring.mesh = ring_mesh
	ring.scale = Vector3(1.0, 0.14, 1.0)
	var ring_mat := StandardMaterial3D.new()
	var graphite := SynAxesThemeScript.color_graphite()
	ring_mat.albedo_color = Color(graphite.r, graphite.g, graphite.b, 0.88)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring.material_override = ring_mat
	root.add_child(ring)
	var outer := MeshInstance3D.new()
	outer.name = "NebulaShell"
	var outer_mesh := SphereMesh.new()
	outer_mesh.radius = 0.92
	outer_mesh.height = 1.84
	outer.mesh = outer_mesh
	var outer_mat := StandardMaterial3D.new()
	var rust := SynAxesThemeScript.color_quarantine()
	outer_mat.albedo_color = Color(rust.r, rust.g, rust.b, 0.28)
	outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	outer.material_override = outer_mat
	root.add_child(outer)
	var label := Label3D.new()
	var readable: String = String(display_name).strip_edges()
	if readable.is_empty():
		readable = closure_id
	readable = truncate_canvas_title(readable, 28)
	label.text = "EXCLUDED\n%s" % readable
	label.pixel_size = 0.01
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0.55, 1.55, 0.0)
	label.modulate = SynAxesThemeScript.color_quarantine()
	label.outline_modulate = Color(1, 1, 1, 0.9)
	label.outline_size = 10
	label.font_size = 26
	root.add_child(label)
	var pick := StaticBody3D.new()
	pick.name = "PickBody"
	pick.collision_layer = 1
	pick.input_ray_pickable = true
	var shape := CollisionShape3D.new()
	var sphere_shape := SphereShape3D.new()
	sphere_shape.radius = 0.85
	shape.shape = sphere_shape
	pick.add_child(shape)
	pick.set_meta("closure_id", closure_id)
	root.add_child(pick)
	return root


static func orient_bar_safe(bar: MeshInstance3D, from_pos: Vector3, to_pos: Vector3) -> void:
	if from_pos.distance_to(to_pos) < 0.001:
		return
	var direction: Vector3 = (to_pos - from_pos).normalized()
	var up_axis: Vector3 = Vector3.UP
	if absf(direction.dot(up_axis)) > 0.98:
		up_axis = Vector3.RIGHT
	bar.look_at_from_position(from_pos, to_pos, up_axis)


static func make_weight_delta_bar(from_pos: Vector3, to_pos: Vector3) -> Array:
	## Amber provisional ghost + warm connector from provisional → effective Weight.
	## Drawn above chunk envelopes (render_priority 2) so Δ always reads on top.
	if from_pos.distance_to(to_pos) < 0.015:
		return []
	var mid: Vector3 = (from_pos + to_pos) * 0.5
	var dist: float = from_pos.distance_to(to_pos)
	var amber := Color(0.92, 0.58, 0.08, 0.92)
	var bar := MeshInstance3D.new()
	bar.name = "WeightDeltaBar"
	var box := BoxMesh.new()
	box.size = Vector3(0.045, 0.045, maxf(dist, 0.06))
	bar.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = amber
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.render_priority = 2
	mat.emission_enabled = true
	mat.emission = Color(0.92, 0.55, 0.08)
	mat.emission_energy = 1.15
	bar.material_override = mat
	orient_bar_safe(bar, mid, to_pos)
	var tick := MeshInstance3D.new()
	tick.name = "WeightDeltaGhost"
	var tick_mesh := SphereMesh.new()
	tick_mesh.radius = 0.18
	tick_mesh.height = 0.36
	tick.mesh = tick_mesh
	tick.position = from_pos
	var tick_mat := StandardMaterial3D.new()
	tick_mat.albedo_color = Color(0.92, 0.58, 0.08, 0.62)
	tick_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tick_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tick_mat.render_priority = 2
	tick_mat.emission_enabled = true
	tick_mat.emission = Color(0.92, 0.58, 0.08)
	tick_mat.emission_energy = 1.2
	tick.material_override = tick_mat
	var tick_core := MeshInstance3D.new()
	tick_core.name = "WeightDeltaGhostCore"
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.08
	core_mesh.height = 0.16
	tick_core.mesh = core_mesh
	tick_core.position = from_pos
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(1.0, 0.78, 0.22, 0.95)
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.render_priority = 2
	tick_core.material_override = core_mat
	return [bar, tick, tick_core]


static func make_tension_bar(from_pos: Vector3, ghost_to: Vector3) -> Array:
	## Returns [bar MeshInstance3D, diamond endpoint MeshInstance3D].
	var mid: Vector3 = (from_pos + ghost_to) * 0.5
	var dist: float = from_pos.distance_to(ghost_to)
	var ghost := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.09, 0.09, maxf(dist, 0.08))
	ghost.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.22, 0.36, 0.78)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.material_override = mat
	orient_bar_safe(ghost, mid, ghost_to)
	# Hollow diamond / octahedron-like endpoint at Pattern Space XYZ.
	var tick := MeshInstance3D.new()
	var tick_mesh := BoxMesh.new()
	tick_mesh.size = Vector3(0.28, 0.28, 0.28)
	tick.mesh = tick_mesh
	tick.position = ghost_to
	tick.rotation_degrees = Vector3(45.0, 45.0, 0.0)
	var tick_mat := StandardMaterial3D.new()
	tick_mat.albedo_color = Color(0.14, 0.18, 0.32, 0.55)
	tick_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tick_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tick_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tick.material_override = tick_mat
	var tick_core := MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.08
	core_mesh.height = 0.16
	tick_core.mesh = core_mesh
	tick_core.position = ghost_to
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(0.2, 0.24, 0.4, 0.9)
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tick_core.material_override = core_mat
	return [ghost, tick, tick_core]


static func ensure_reference_axes(world_root: Node3D) -> void:
	if world_root == null:
		return
	if not world_root.has_node("ReferenceAxes"):
		var axes := Node3D.new()
		axes.name = "ReferenceAxes"
		world_root.add_child(axes)
		var grid: Color = SynAxesThemeScript.color_grid()
		grid.a = 0.55
		var tick: Color = SynAxesThemeScript.color_grid_tick()
		tick.a = 0.7
		# Architectural floor grid hairlines.
		for i in range(-6, 7):
			var x: float = float(i) * 1.0
			_add_axis_bar(axes, Vector3(12.0, 0.008, 0.012), Vector3(0.0, 0.0, x), grid)
			_add_axis_bar(axes, Vector3(0.012, 0.008, 12.0), Vector3(x, 0.0, 0.0), grid)
		_add_axis_bar(axes, Vector3(14.0, 0.012, 0.02), Vector3.ZERO, tick)
		_add_axis_bar(axes, Vector3(0.02, 7.0, 0.02), Vector3(0.0, 3.5, 0.0), tick)
		_add_axis_bar(axes, Vector3(0.02, 0.012, 14.0), Vector3.ZERO, tick)
		# Keep 3D poles inside the unobstructed canvas (below toolbar / clear of rim).
		_add_pole_label(axes, "PoleHLeft", "Past", Vector3(-5.4, 0.15, 0.0))
		_add_pole_label(axes, "PoleHRight", "Future", Vector3(5.4, 0.15, 0.0))
		_add_pole_label(axes, "PoleVTop", "Distal", Vector3(0.0, 4.55, 0.0))
		_add_pole_label(axes, "PoleVBottom", "Deep", Vector3(0.0, -0.2, 0.0))


static func sync_reference_axis_labels(
	world_root: Node3D,
	poles: Dictionary,
	drawer_open: bool = false
) -> void:
	## Keep 3D floor poles in sync with the active H/V projection pair.
	if world_root == null or not world_root.has_node("ReferenceAxes"):
		return
	var axes: Node3D = world_root.get_node("ReferenceAxes") as Node3D
	_set_named_pole(axes, "PoleHLeft", str(poles.get("h_left", "Past")))
	_set_named_pole(axes, "PoleHRight", str(poles.get("h_right", "Future")))
	_set_named_pole(axes, "PoleVTop", str(poles.get("v_top", "Distal")))
	_set_named_pole(axes, "PoleVBottom", str(poles.get("v_bottom", "Deep")))
	# Pull the right pole inward when the Inspector covers the far edge.
	var right_label: Label3D = axes.get_node_or_null("PoleHRight") as Label3D
	if right_label:
		right_label.position = Vector3(3.35 if drawer_open else 5.4, 0.15, 0.0)
	var top_label: Label3D = axes.get_node_or_null("PoleVTop") as Label3D
	if top_label:
		top_label.position = Vector3(0.0, 4.55, 0.0)


static func truncate_canvas_title(text: String, max_chars: int = 34) -> String:
	var trimmed: String = String(text).strip_edges()
	if trimmed.length() <= max_chars:
		return trimmed
	if max_chars <= 1:
		return "…"
	return trimmed.substr(0, maxi(max_chars - 1, 1)) + "…"


static func format_magnitude_readout(magnitude: float, delta: float = 0.0) -> String:
	if absf(delta) > 0.009:
		return "M %.2f\nΔ%+.2f" % [magnitude, delta]
	return "M %.2f" % magnitude


static func layout_overlay_poles(
	pole_top: Label,
	pole_right: Label,
	drawer_open: bool,
	inspector_span: float = 340.0
) -> void:
	## 2D pole captions stay below the toolbar and clear of an open Inspector.
	if pole_top:
		pole_top.offset_top = 88.0
		pole_top.offset_bottom = 110.0
	if pole_right:
		var right_pad: float = 24.0
		if drawer_open:
			right_pad = maxf(inspector_span, 340.0) + 36.0
		pole_right.offset_right = -right_pad
		pole_right.offset_left = -right_pad - 120.0


static func _set_named_pole(axes: Node3D, node_name: String, text: String) -> void:
	if axes == null:
		return
	var label: Label3D = axes.get_node_or_null(node_name) as Label3D
	if label:
		label.text = text


static func _add_pole_label(parent_node: Node3D, node_name: String, text: String, label_position: Vector3) -> void:
	var label := Label3D.new()
	label.name = node_name
	label.text = text
	label.position = label_position
	label.pixel_size = 0.01
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	SynAxesThemeScript.style_label3d_ink(label, false)
	parent_node.add_child(label)


static func _add_axis_bar(parent_node: Node3D, size: Vector3, bar_position: Vector3, tint: Color) -> void:
	var bar := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	bar.mesh = box
	bar.position = bar_position
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bar.material_override = mat
	parent_node.add_child(bar)
