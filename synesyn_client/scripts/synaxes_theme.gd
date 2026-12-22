@tool
extends RefCounted
## Nordic / Swiss spatial theme for SynAxes (Pillars 01–04).
## Programmatic Theme + mineral palette shared by HUD and 3D materials.

class_name SynAxesTheme

const HEX_CANVAS_ZENITH := "#EEF2F7"
const HEX_CANVAS_HORIZON := "#E7ECF3"
const HEX_CHUNK_INK := "#3A4659"
const HEX_GRID := "#D0D7E2"
const HEX_GRID_TICK := "#9AA5B8"
const HEX_HAIRLINE := "#D8DEE8"
const HEX_INK_PRIMARY := "#181E29"
const HEX_INK_SECONDARY := "#525E70"
const HEX_INK_MUTED := "#8591A4"
const HEX_PROVENANCE := "#46619C"
const HEX_ADMISSIBILITY := "#2E7D78"
const HEX_RELATIONAL := "#6E5D9B"
const HEX_OVERRIDE := "#C77734"
const HEX_QUARANTINE := "#B34B45"
const HEX_GRAPHITE := "#353B47"

const FONT_SANS_PATH := "res://tools/fonts/Inter/static/Inter_18pt-Regular.ttf"
const FONT_SANS_BOLD_PATH := "res://tools/fonts/Inter/static/Inter_18pt-SemiBold.ttf"
const FONT_MONO_PATH := "res://tools/fonts/Roboto_Mono/static/RobotoMono-Regular.ttf"

const CORNER_RADIUS := 12
const FROST_ALPHA := 0.88


static func hex(color_hex: String, alpha: float = 1.0) -> Color:
	var c: Color = Color.html(color_hex)
	c.a = alpha
	return c


static func color_canvas_zenith() -> Color:
	return hex(HEX_CANVAS_ZENITH)


static func color_canvas_horizon() -> Color:
	return hex(HEX_CANVAS_HORIZON)


static func color_grid() -> Color:
	return hex(HEX_GRID)


static func color_grid_tick() -> Color:
	return hex(HEX_GRID_TICK)


static func color_ink_primary() -> Color:
	return hex(HEX_INK_PRIMARY)


static func color_ink_secondary() -> Color:
	return hex(HEX_INK_SECONDARY)


static func color_ink_muted() -> Color:
	return hex(HEX_INK_MUTED)


static func color_provenance() -> Color:
	return hex(HEX_PROVENANCE)


static func color_admissibility() -> Color:
	return hex(HEX_ADMISSIBILITY)


static func color_relational() -> Color:
	return hex(HEX_RELATIONAL)


static func color_override() -> Color:
	return hex(HEX_OVERRIDE)


static func color_quarantine() -> Color:
	return hex(HEX_QUARANTINE)


static func color_graphite() -> Color:
	return hex(HEX_GRAPHITE)


static func color_frost_fill() -> Color:
	return Color(1.0, 1.0, 1.0, FROST_ALPHA)


static func color_chunk_ink() -> Color:
	return hex(HEX_CHUNK_INK)


static func color_hairline() -> Color:
	return hex(HEX_HAIRLINE)


static func color_shadow() -> Color:
	return Color(0.09, 0.12, 0.18, 0.08)


static func mineral_for_factor(factor_id: String) -> Color:
	match String(factor_id).strip_edges().to_lower():
		"provenance":
			return color_provenance()
		"admissibility":
			return color_admissibility()
		"relational":
			return color_relational()
		_:
			return color_ink_secondary()


static func palette_hex_map() -> Dictionary:
	return {
		"canvas_zenith": HEX_CANVAS_ZENITH,
		"canvas_horizon": HEX_CANVAS_HORIZON,
		"chunk_ink": HEX_CHUNK_INK,
		"grid": HEX_GRID,
		"grid_tick": HEX_GRID_TICK,
		"hairline": HEX_HAIRLINE,
		"ink_primary": HEX_INK_PRIMARY,
		"ink_secondary": HEX_INK_SECONDARY,
		"ink_muted": HEX_INK_MUTED,
		"provenance": HEX_PROVENANCE,
		"admissibility": HEX_ADMISSIBILITY,
		"relational": HEX_RELATIONAL,
		"override": HEX_OVERRIDE,
		"quarantine": HEX_QUARANTINE,
		"graphite": HEX_GRAPHITE,
	}


static func load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var loaded: Resource = load(path)
		if loaded is Font:
			return loaded
	return ThemeDB.fallback_font


static func make_frosted_style(radius: int = CORNER_RADIUS) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color_frost_fill()
	style.border_color = color_hairline()
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	style.shadow_color = color_shadow()
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 3)
	return style


static func make_pill_style(fill: Color = Color(1, 1, 1, 0.9), radius: int = 18) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = color_hairline()
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	style.shadow_color = color_shadow()
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 2)
	return style


static func make_text_edit_style() -> StyleBoxFlat:
	## Light Nordic paper field — high-contrast ink on pale frost (never dark fill).
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.985, 0.988, 0.995, 0.98)
	style.border_color = color_hairline()
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


static func apply_text_edit_style(edit: TextEdit) -> void:
	if edit == null:
		return
	var normal: StyleBoxFlat = make_text_edit_style()
	var focus: StyleBoxFlat = make_text_edit_style()
	focus.border_color = Color(color_provenance().r, color_provenance().g, color_provenance().b, 0.55)
	edit.add_theme_stylebox_override("normal", normal)
	edit.add_theme_stylebox_override("focus", focus)
	edit.add_theme_stylebox_override("read_only", normal)
	edit.add_theme_color_override("font_color", color_ink_primary())
	edit.add_theme_color_override("font_placeholder_color", color_ink_muted())
	edit.add_theme_color_override("caret_color", color_ink_primary())


static func make_overton_reticle_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0)
	style.border_color = Color(color_ink_secondary().r, color_ink_secondary().g, color_ink_secondary().b, 0.35)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	return style


static func build_theme() -> Theme:
	var theme := Theme.new()
	var font_sans: Font = load_font(FONT_SANS_PATH)
	var font_bold: Font = load_font(FONT_SANS_BOLD_PATH)
	var font_mono: Font = load_font(FONT_MONO_PATH)
	theme.default_font = font_sans
	theme.default_font_size = 14
	theme.set_color("font_color", "Label", color_ink_primary())
	theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
	theme.set_font("font", "Label", font_sans)
	theme.set_font("font", "Button", font_sans)
	theme.set_font("font", "LineEdit", font_mono)
	theme.set_font("font", "TextEdit", font_sans)
	theme.set_font("font", "OptionButton", font_sans)
	theme.set_color("font_color", "Button", color_ink_primary())
	theme.set_color("font_hover_color", "Button", color_ink_primary())
	theme.set_color("font_pressed_color", "Button", color_ink_primary())
	theme.set_color("font_disabled_color", "Button", color_ink_muted())
	var btn_normal: StyleBoxFlat = make_pill_style(Color(1, 1, 1, 0.92), 10)
	var btn_hover: StyleBoxFlat = make_pill_style(Color(0.97, 0.98, 1.0, 0.96), 10)
	var btn_pressed: StyleBoxFlat = make_pill_style(hex(HEX_PROVENANCE, 0.18), 10)
	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("disabled", "Button", make_pill_style(Color(1, 1, 1, 0.55), 10))
	theme.set_stylebox("panel", "Panel", make_frosted_style())
	theme.set_stylebox("panel", "PanelContainer", make_frosted_style())
	theme.set_color("font_color", "LineEdit", color_ink_primary())
	theme.set_color("font_placeholder_color", "LineEdit", color_ink_muted())
	theme.set_color("font_color", "TextEdit", color_ink_primary())
	theme.set_color("font_placeholder_color", "TextEdit", color_ink_muted())
	var text_edit_style: StyleBoxFlat = make_text_edit_style()
	theme.set_stylebox("normal", "TextEdit", text_edit_style)
	theme.set_stylebox("focus", "TextEdit", text_edit_style)
	theme.set_stylebox("read_only", "TextEdit", text_edit_style)
	theme.set_constant("separation", "VBoxContainer", 8)
	theme.set_constant("separation", "HBoxContainer", 8)
	# Keep bold/mono available via named theme fonts.
	theme.set_font("bold", "SynAxes", font_bold)
	theme.set_font("mono", "SynAxes", font_mono)
	return theme


static func make_daylight_environment() -> Environment:
	## Cool architectural mist — avoid washed-out pure white from high exposure.
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = color_canvas_horizon()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = color_canvas_zenith()
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	env.glow_enabled = false
	env.ssao_enabled = false
	return env


static func apply_world_environment(world_env: WorldEnvironment) -> void:
	if world_env == null:
		return
	world_env.environment = make_daylight_environment()


static func is_headless_runtime() -> bool:
	return DisplayServer.get_name() == "headless" or OS.has_feature("headless")


static func style_label3d_ink(label: Label3D, primary: bool = true) -> void:
	if label == null:
		return
	label.modulate = color_ink_primary() if primary else color_ink_secondary()
	label.outline_modulate = Color(1, 1, 1, 0.92)
	label.outline_size = 8
	label.font_size = 26 if primary else 22


static func style_label3d_chunk(label: Label3D) -> void:
	## Dark slate ink for chunk halo badges on the cool mist canvas.
	if label == null:
		return
	label.modulate = color_chunk_ink()
	label.outline_modulate = Color(1, 1, 1, 0.96)
	label.outline_size = 10
	label.font_size = 24
