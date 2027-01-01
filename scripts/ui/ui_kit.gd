class_name UIKit

## The game's shared look for panels, labels, buttons and icons: deep-sea glass
## with a teal frame, pale text, and gold for whatever the player should do next.

const GLASS := Color(0.045, 0.11, 0.14)
const RAISED := Color(0.10, 0.20, 0.23)
const LINE := Color(0.20, 0.46, 0.45)
const TEXT := Color(0.93, 0.98, 0.96)
const TEXT_SOFT := Color(0.68, 0.81, 0.80)
const TEAL := Color(0.15, 0.49, 0.47)
const TEAL_LIGHT := Color(0.47, 0.86, 0.79)
const CORAL := Color(0.90, 0.44, 0.33)
const GOLD := Color(0.96, 0.76, 0.32)
const GOLD_INK := Color(0.28, 0.19, 0.03)

## The font file starts at its lightest weight, which is too thin over a bright
## beach. These two are heavier cuts of the same file.
const FONT := preload("res://assets/fonts/fredoka_text.tres")
const TITLE := preload("res://assets/fonts/fredoka_title.tres")
const GLYPHS := "res://assets/ui/glyphs/%s.svg"
const PORTRAITS := "res://assets/ui/portraits/%s.png"


static func label(words: String, size_px: int, colour := TEXT, wrap := false) -> Label:
	var made := Label.new()
	made.text = words
	made.add_theme_font_override("font", FONT)
	made.add_theme_font_size_override("font_size", size_px)
	made.add_theme_color_override("font_color", colour)
	made.add_theme_constant_override("outline_size", 0)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made


static func title(words: String, size_px: int, colour := TEXT, wrap := false) -> Label:
	var made := label(words, size_px, colour, wrap)
	made.add_theme_font_override("font", TITLE)
	return made


static func box(fill: Color, radius: int, edge := Color.TRANSPARENT, border := 0, margin := 0) -> StyleBoxFlat:
	var made := StyleBoxFlat.new()
	made.bg_color = fill
	made.set_corner_radius_all(radius)
	made.corner_detail = 10
	made.set_border_width_all(border)
	made.border_color = edge
	made.set_content_margin_all(margin)
	return made


static func panel(style: StyleBox) -> PanelContainer:
	var made := PanelContainer.new()
	made.add_theme_stylebox_override("panel", style)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func glyph(id: String, size_px: float, colour := TEXT) -> TextureRect:
	var made := TextureRect.new()
	made.texture = load(GLYPHS % id)
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	made.custom_minimum_size = Vector2(size_px, size_px)
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.self_modulate = colour
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


## An icon on a round tile of colour.
static func badge(id: String, size_px: float, fill: Color, colour := TEXT) -> PanelContainer:
	var made := panel(box(fill, int(size_px * 0.5)))
	made.custom_minimum_size = Vector2(size_px, size_px)
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, int(size_px * 0.22))
	pad.add_child(glyph(id, size_px * 0.5, colour))
	made.add_child(pad)
	return made


## A round picture of somebody, or their initial when there is no picture.
static func portrait(who: String, called: String, size_px: float) -> PanelContainer:
	var made := panel(box(TEAL, int(size_px * 0.5)))
	made.custom_minimum_size = Vector2(size_px, size_px)
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	made.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	if ResourceLoader.exists(PORTRAITS % who):
		var face := TextureRect.new()
		face.texture = load(PORTRAITS % who)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		made.add_child(face)
	else:
		var initial := label(called.trim_prefix("Dr. ").trim_prefix("Captain ").left(1), int(size_px * 0.5), TEXT)
		initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		made.add_child(initial)
	return made


## kind is "primary", "gold", "soft" or "danger".
static func button(words: String, kind := "primary", size_px := 24, height := 56.0) -> Button:
	var made := Button.new()
	made.text = words
	made.custom_minimum_size.y = height
	made.add_theme_font_override("font", TITLE)
	made.add_theme_font_size_override("font_size", size_px)
	made.add_theme_constant_override("outline_size", 0)
	var fill: Color = {"primary": TEAL, "gold": GOLD, "soft": RAISED, "danger": CORAL}[kind]
	var ink := GOLD_INK if kind == "gold" else TEXT
	var edge := LINE if kind == "soft" else fill.lightened(0.12)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var tone := fill
		match state:
			"hover": tone = fill.lightened(0.10)
			"pressed": tone = fill.darkened(0.10)
			"disabled": tone = Color(fill, 0.45)
		var style := box(tone, int(height * 0.32), edge, 2, 8)
		style.content_margin_left = 20
		style.content_margin_right = 20
		if state == "focus":
			style.draw_center = false
			style.border_color = GOLD if kind != "gold" else TEXT
			style.set_border_width_all(4)
		made.add_theme_stylebox_override(state, style)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		made.add_theme_color_override(state, ink)
	made.add_theme_color_override("font_disabled_color", Color(ink, 0.6))
	return made


## A key as it looks on the keyboard, and what it does.
static func key_hint(key: String, does: String, size_px := 19) -> HBoxContainer:
	var made := row(10)
	var cap := panel(box(RAISED.lightened(0.14), 8, TEXT_SOFT, 2, 2))
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.add_child(pad(title(key, size_px, TEXT), 8, 0, 8, 0))
	made.add_child(cap)
	made.add_child(label(does, size_px))
	return made


static func pad(child: Control, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var made := MarginContainer.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_theme_constant_override("margin_left", left)
	made.add_theme_constant_override("margin_top", top)
	made.add_theme_constant_override("margin_right", right)
	made.add_theme_constant_override("margin_bottom", bottom)
	made.add_child(child)
	return made


static func column(gap: int) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.add_theme_constant_override("separation", gap)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func row(gap: int) -> HBoxContainer:
	var made := HBoxContainer.new()
	made.add_theme_constant_override("separation", gap)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made
