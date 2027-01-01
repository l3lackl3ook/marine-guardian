class_name Conversation
extends Control

## The talking panel: who speaks, what they say, and up to three answers.
## Await play(); it returns the index of the chosen answer, or -1.

signal _answered(index: int)

const LETTERS_PER_SECOND := 55.0

var is_open := false

var _panel: PanelContainer
var _portrait: TextureRect
var _portrait_ring: Panel
var _name: Label
var _name_tag: PanelContainer
var _text: Label
var _next: Label
var _choices: VBoxContainer
var _shown := 0.0
var _fade: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _paper(Color(UIKit.GLASS, 0.97), 26, UIKit.LINE))
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.offset_left = -520
	_panel.offset_right = 520
	_panel.offset_top = -216
	_panel.offset_bottom = -44
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 196)
	pad.add_theme_constant_override("margin_right", 34)
	pad.add_theme_constant_override("margin_top", 30)
	pad.add_theme_constant_override("margin_bottom", 18)
	_panel.add_child(pad)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	pad.add_child(column)
	_text = UIKit.label("", 28, UIKit.TEXT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(800, 76)
	column.add_child(_text)
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 8)
	column.add_child(_choices)
	_next = UIKit.label("", 18, UIKit.TEAL_LIGHT)
	_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(_next)

	_portrait_ring = Panel.new()
	_portrait_ring.add_theme_stylebox_override("panel", _paper(UIKit.TEAL, 84, UIKit.LINE))
	_portrait_ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_panel.add_child(_portrait_ring)
	_portrait_ring.top_level = true
	_portrait_ring.size = Vector2(168, 168)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait_ring.add_child(_portrait)
	_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_name_tag = PanelContainer.new()
	var tag := _paper(UIKit.TEAL, 16, UIKit.TEAL)
	tag.set_content_margin_all(6)
	tag.content_margin_left = 20
	tag.content_margin_right = 20
	_name_tag.add_theme_stylebox_override("panel", tag)
	_name = UIKit.label("", 24, UIKit.TEXT)
	_name_tag.add_child(_name)
	_panel.add_child(_name_tag)
	_name_tag.top_level = true
	set_process(false)


func play(script: Array[Dictionary], answers := PackedStringArray()) -> int:
	if script.is_empty() and answers.is_empty():
		return -1
	_open()
	var picked := -1
	for i in script.size():
		var last := i == script.size() - 1
		_show_line(script[i], answers if last else PackedStringArray())
		picked = await _answered
	_close()
	return picked


func _show_line(line: Dictionary, answers: PackedStringArray) -> void:
	_name.text = line["name"]
	_name_tag.visible = line["name"] != ""
	var face: String = UIKit.PORTRAITS % line["who"]
	var known: bool = line["who"] != "" and ResourceLoader.exists(face)
	_portrait_ring.visible = known
	if known:
		_portrait.texture = load(face)
	_text.text = line["text"]
	for old in _choices.get_children():
		old.queue_free()
	for i in answers.size():
		var button := _choice(i, answers[i])
		_choices.add_child(button)
		if i == 0:
			button.grab_focus.call_deferred()
	_choices.visible = not answers.is_empty()
	_next.text = "Choose with 1 to %d, or click" % answers.size() if answers else "E  next"
	_shown = 0.0
	_text.visible_characters = 0
	if Settings.reduced_motion:
		_reveal()
	set_process(true)
	AudioManager.play_sfx_path(GameManager.SFX_CLICK, -16.0, 0.1)


func _process(delta: float) -> void:
	_shown += delta * LETTERS_PER_SECOND
	if _text.visible_characters >= 0:
		_text.visible_characters = int(_shown)
		if _shown >= _text.text.length():
			_reveal()
	var corner := _panel.global_position
	_portrait_ring.global_position = corner + Vector2(14, _panel.size.y * 0.5 - 84.0)
	_name_tag.global_position = corner + Vector2(184, -24)


func _reveal() -> void:
	_text.visible_characters = -1


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	var asking := _choices.visible
	if event is InputEventKey and event.pressed and not event.echo and asking:
		var number: int = event.physical_keycode - KEY_1
		if number >= 0 and number < _choices.get_child_count():
			get_viewport().set_input_as_handled()
			_answered.emit(number)
			return
	if asking:
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or click:
		get_viewport().set_input_as_handled()
		if _text.visible_characters >= 0:
			_reveal()
		else:
			_answered.emit(-1)


func _open() -> void:
	is_open = true
	visible = true
	Pointer.release()
	if _fade:
		_fade.kill()
	if modulate.a < 1.0 or Settings.reduced_motion:
		modulate.a = 1.0
	_panel.pivot_offset = _panel.size * Vector2(0.5, 1.0)


func _close() -> void:
	is_open = false
	set_process(false)
	Pointer.hold()
	if Settings.reduced_motion:
		visible = false
		return
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 0.0, 0.14).set_ease(Tween.EASE_OUT)
	_fade.tween_callback(func() -> void:
		visible = false
		modulate.a = 1.0)


func _choice(index: int, words: String) -> Button:
	var button := UIKit.button("%d   %s" % [index + 1, words], "soft", 25, 50)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state in ["hover", "focus", "pressed"]:
		button.add_theme_stylebox_override(state, UIKit.box(UIKit.TEAL, 16, UIKit.TEAL, 2, 8))
		button.get_theme_stylebox(state).content_margin_left = 20
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, UIKit.TEXT)
	button.pressed.connect(func() -> void: _answered.emit(index))
	button.mouse_entered.connect(button.grab_focus)
	return button


func _paper(fill: Color, radius: int, edge: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.set_border_width_all(3)
	box.border_color = edge
	box.shadow_color = Color(0.05, 0.12, 0.16, 0.28)
	box.shadow_size = 10
	box.shadow_offset = Vector2(0, 4)
	return box
