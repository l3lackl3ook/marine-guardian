extends CanvasLayer

## What stays on screen while playing: one goal chip, the minimap with the
## time, whatever bar matters right now, one prompt, and short messages. Long
## things (journal, map, contacts) live on Khem's phone.

const EDGE := 28.0
const ITEM_ICONS := "res://assets/ui/icons/icon_%s.png"
const ITEM_ICON := {"underwater_camera": "camera", "oxygen_tank": "oxygen", "research_log": "quest",
	"guitar": "guitar", "water": "water", "mango": "mango", "beer": "beer", "cocktail": "cocktail", "noodles": "noodles"}

var root: Control
var conversation: Conversation
var goal_label: Label
var chapter_label: Label

var _goal_box: PanelContainer
var _facts: HBoxContainer
var _corner: VBoxContainer
var _clock: PanelContainer
var _bag: HBoxContainer
var _keys: HBoxContainer
var _prompt: PanelContainer
var _toast: PanelContainer
var _toast_label: Label
var _oxygen: Bar
var _stamina: Bar
var _reticle: Panel
var _vignette: ColorRect
var _fade: ColorRect
var _help: Control
var _camera_overlay: CanvasLayer

var _player: Node
var _diving := false
var _hidden := false
var _toast_tween: Tween


## A slim gauge with its icon. It only shows while it has something to say.
class Bar:
	extends HBoxContainer

	const WIDTH := 330.0
	## 1 to stay on screen, 0 to fade away.
	var wanted := 1.0
	var _gauge := ProgressBar.new()
	var _fill: StyleBoxFlat
	var _calm: Color
	var _icon: TextureRect

	func setup(icon: String, colour: Color) -> Bar:
		_calm = colour
		add_theme_constant_override("separation", 10)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icon = UIKit.glyph(icon, 30, colour)
		add_child(_icon)
		_gauge.max_value = 1.0
		_gauge.step = 0.001
		_gauge.show_percentage = false
		_gauge.custom_minimum_size = Vector2(WIDTH, 16)
		_gauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fill = UIKit.box(colour, 8)
		_gauge.add_theme_stylebox_override("fill", _fill)
		_gauge.add_theme_stylebox_override("background", UIKit.box(Color(UIKit.GLASS, 0.8), 8, Color(1, 1, 1, 0.35), 2))
		add_child(_gauge)
		return self

	func _process(delta: float) -> void:
		modulate.a = move_toward(modulate.a, wanted, delta * 3.0)

	func show_ratio(ratio: float) -> void:
		_gauge.value = ratio
		var colour := UIKit.CORAL if ratio < 0.25 else _calm
		_fill.bg_color = colour
		_icon.self_modulate = colour


func _ready() -> void:
	layer = 10
	add_to_group("hud")
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_vignette = _sheet(Color(0.7, 0.05, 0.05, 0.0))
	_build_goal()
	_build_corner()
	_build_bars()
	_build_bag()
	_build_messages()
	conversation = Conversation.new()
	root.add_child(conversation)
	_build_help()
	_fade = _sheet(Color(0, 0, 0, 0))
	_camera_overlay = CanvasLayer.new()
	_camera_overlay.set_script(load("res://scripts/camera_overlay.gd"))
	add_child(_camera_overlay)

	GameManager.photos_changed.connect(_refresh_facts)
	GameManager.companion_changed.connect(func(_id: String) -> void: _refresh_facts())
	GameManager.stamina_changed.connect(_on_stamina_changed)
	GameManager.time_changed.connect(func(_day: int, _hour: float) -> void: _refresh_clock())
	GameManager.inventory_changed.connect(_refresh_bag)
	Story.changed.connect(_refresh_goal)
	Story.chapter_started.connect(_show_chapter)
	Story.clue_found.connect(func(id: String) -> void:
		show_toast("New in your journal: %s" % StoryTable.CLUES[id]["title"], UIKit.GOLD))
	Story.quest_started.connect(func(id: String) -> void:
		show_toast("New favour: %s" % StoryTable.SIDE[id]["title"], UIKit.TEAL_LIGHT))
	Story.quest_finished.connect(func(id: String) -> void:
		show_toast("Done: %s" % StoryTable.SIDE[id]["title"], UIKit.TEAL_LIGHT))
	_refresh_goal()
	_refresh_facts()
	_refresh_clock()
	_refresh_bag()


# --- Building ------------------------------------------------------------

func _sheet(colour: Color) -> ColorRect:
	var sheet := ColorRect.new()
	sheet.color = colour
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return sheet


func _chip(radius := 18, margin := 12) -> PanelContainer:
	return UIKit.panel(UIKit.box(Color(UIKit.GLASS, 0.80), radius, Color(UIKit.LINE, 0.7), 2, margin))


func _build_goal() -> void:
	var column := UIKit.column(8)
	root.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	column.position = Vector2(EDGE, EDGE)
	_goal_box = _chip()
	column.add_child(_goal_box)
	var line := UIKit.row(14)
	_goal_box.add_child(line)
	line.add_child(UIKit.badge("goal", 50, UIKit.GOLD, UIKit.GOLD_INK))
	var words := UIKit.column(-2)
	line.add_child(words)
	chapter_label = UIKit.label("", 19, UIKit.GOLD)
	words.add_child(chapter_label)
	goal_label = UIKit.title("", 25, UIKit.TEXT, true)
	goal_label.custom_minimum_size.x = 370
	words.add_child(goal_label)
	_facts = UIKit.row(8)
	column.add_child(_facts)


## Minimap, with the hour under it.
func _build_corner() -> void:
	_corner = UIKit.column(6)
	root.add_child(_corner)
	_corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_corner.offset_right = -EDGE
	_corner.offset_top = EDGE - 6
	var map := Control.new()
	map.set_script(load("res://scripts/minimap.gd"))
	map.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_corner.add_child(map)
	_clock = _chip(16, 5)
	_clock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_corner.add_child(_clock)


func _build_bars() -> void:
	var stack := UIKit.column(6)
	root.add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	stack.grow_horizontal = Control.GROW_DIRECTION_BOTH
	stack.grow_vertical = Control.GROW_DIRECTION_BEGIN
	stack.offset_bottom = -34
	_oxygen = Bar.new().setup("air", Color(0.35, 0.80, 0.95))
	_stamina = Bar.new().setup("run", Color(0.55, 0.85, 0.45))
	stack.add_child(_oxygen)
	stack.add_child(_stamina)
	_oxygen.visible = false
	_stamina.modulate.a = 0.0
	_reticle = Panel.new()
	_reticle.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.8), 4))
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_reticle)
	_reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_reticle.size = Vector2(8, 8)
	_reticle.position -= Vector2(4, 4)
	_reticle.visible = false


func _build_bag() -> void:
	_bag = UIKit.row(8)
	root.add_child(_bag)
	_bag.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_bag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bag.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bag.offset_right = -EDGE
	_bag.offset_bottom = -EDGE
	_keys = UIKit.row(18)
	root.add_child(_keys)
	_keys.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_keys.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_keys.offset_left = EDGE
	_keys.offset_bottom = -EDGE
	var chip := _chip(14, 6)
	var line := UIKit.row(20)
	line.add_child(UIKit.key_hint("M", "Phone", 18))
	line.add_child(UIKit.key_hint("H", "Help", 18))
	chip.add_child(line)
	_keys.add_child(chip)


func _build_messages() -> void:
	_prompt = _chip(18, 8)
	root.add_child(_prompt)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.offset_top = -158
	_prompt.visible = false
	_toast = _chip(20, 12)
	root.add_child(_toast)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 96
	_toast_label = UIKit.title("", 25)
	_toast.add_child(UIKit.pad(_toast_label, 10, 0, 10, 0))
	_toast.modulate.a = 0.0


func _build_help() -> void:
	_help = Control.new()
	root.add_child(_help)
	_help.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_help.visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.06, 0.08, 0.62)
	_help.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	_help.add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := UIKit.panel(UIKit.box(Color(UIKit.GLASS, 0.96), 28, UIKit.LINE, 2, 34))
	middle.add_child(card)
	var column := UIKit.column(22)
	card.add_child(column)
	var title := UIKit.title("How to play", 36, UIKit.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	column.add_child(HowTo.new())
	var close := UIKit.button("Got it", "gold", 26, 60)
	close.custom_minimum_size.x = 240
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(_close_help)
	column.add_child(close)


# --- What it shows -------------------------------------------------------

func _refresh_goal() -> void:
	goal_label.text = Story.goal()
	chapter_label.text = Story.chapter_title()


func _refresh_facts() -> void:
	for old in _facts.get_children():
		old.queue_free()
	_facts.add_child(_fact("fish", "%d / %d" % [GameManager.discovered_count(), GameManager.total_species()]))
	if GameManager.has_companion():
		_facts.add_child(_fact("person", GameManager.companion_name()))


func _fact(icon: String, words: String) -> PanelContainer:
	var chip := _chip(14, 5)
	var line := UIKit.row(8)
	line.add_child(UIKit.glyph(icon, 26, UIKit.TEAL_LIGHT))
	line.add_child(UIKit.label(words, 20))
	chip.add_child(UIKit.pad(line, 8, 0, 8, 0))
	return chip


func _refresh_clock() -> void:
	for old in _clock.get_children():
		old.queue_free()
	var line := UIKit.row(8)
	var night := GameManager.is_night()
	line.add_child(UIKit.glyph("moon" if night else "sun", 24, Color(0.75, 0.85, 1.0) if night else UIKit.GOLD))
	line.add_child(UIKit.title(GameManager.hour_string(), 21))
	line.add_child(UIKit.label("Day %d" % GameManager.day, 19, UIKit.TEXT_SOFT))
	_clock.add_child(UIKit.pad(line, 8, 0, 10, 0))


## Everything Khem carries, at a glance. A ring marks what he wears.
func _refresh_bag() -> void:
	for old in _bag.get_children():
		old.queue_free()
	for item: Dictionary in GameManager.inventory + GameManager.consumables:
		var slot := UIKit.panel(UIKit.box(Color(UIKit.GLASS, 0.80), 27, UIKit.TEAL_LIGHT if item.get("equipped", false) else Color(UIKit.LINE, 0.7), 3, 9))
		slot.custom_minimum_size = Vector2(54, 54)
		slot.add_child(_item_picture(item["id"]))
		if int(item.get("count", 0)) > 1:
			var count := UIKit.title(str(int(item["count"])), 18)
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			slot.add_child(count)
		_bag.add_child(slot)
	var suit := _chip(16, 6)
	suit.add_child(UIKit.key_hint("V", "Suit", 18))
	_bag.add_child(suit)


func _item_picture(id: String) -> Control:
	if not ITEM_ICON.has(id):
		var drawn := GearIcon.new()
		drawn.kind = "fins" if id == "dive_fins" else "pack"
		drawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return drawn
	var picture := TextureRect.new()
	picture.texture = load(ITEM_ICONS % ITEM_ICON[id])
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


## A title card for a new chapter. It never blocks: Khem can walk on under it.
func _show_chapter(index: int) -> void:
	var card := UIKit.column(-2)
	for line: Array in [["Chapter %d" % index, 32, UIKit.GOLD], [StoryTable.CHAPTERS[index], 70, UIKit.TEXT]]:
		var label := UIKit.title(line[0], line[1], line[2])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_shadow_color", Color(0.02, 0.10, 0.14, 0.75))
		label.add_theme_constant_override("shadow_offset_y", 3)
		label.add_theme_constant_override("shadow_outline_size", 14)
		card.add_child(label)
	root.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.offset_top = 190
	card.modulate.a = 0.0
	var show := create_tween()
	show.tween_property(card, "modulate:a", 1.0, 0.0 if Settings.reduced_motion else 0.5)
	show.tween_interval(3.2)
	show.tween_property(card, "modulate:a", 0.0, 0.7)
	show.tween_callback(card.queue_free)


func show_toast(text: String, color := UIKit.TEXT) -> void:
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", color)
	_toast.reset_size()
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.15)
	_toast_tween.tween_interval(1.4 + text.length() * 0.035)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)


func _on_prompt(text: String) -> void:
	for old in _prompt.get_children():
		_prompt.remove_child(old)
		old.queue_free()
	_prompt.visible = text != "" and not _hidden
	if text != "":
		_prompt.add_child(UIKit.key_hint("E", text, 24))
		_prompt.reset_size()


func _on_oxygen_changed(current: float, maximum: float) -> void:
	var ratio := current / maximum
	_oxygen.show_ratio(ratio)
	_vignette.color.a = clampf((0.3 - ratio) / 0.3, 0.0, 1.0) * 0.45
	_set_diving(_player.get("mode") == 1)


## The bar appears when Khem runs and leaves once he has his breath back.
func _on_stamina_changed(current: float, maximum: float) -> void:
	var ratio := current / maximum
	_stamina.show_ratio(ratio)
	_stamina.wanted = 1.0 if ratio < 0.98 else 0.0


func _set_diving(on: bool) -> void:
	_diving = on
	_oxygen.visible = on and not _hidden
	_reticle.visible = on and not _hidden
	_stamina.visible = not on and not _hidden


func _on_photo_result(_species_id: String, is_new: bool, species_name: String) -> void:
	if not Settings.reduced_motion:
		var flash := _sheet(Color(1, 1, 1, 0.6))
		var out := create_tween()
		out.tween_property(flash, "color:a", 0.0, 0.3)
		out.tween_callback(flash.queue_free)
	if is_new:
		show_toast("New in your album: %s" % species_name, UIKit.GOLD)


# --- For the rest of the game --------------------------------------------

func bind_player(player: Node) -> void:
	_player = player
	if player == null:
		return
	_set_diving(player.get("mode") == 1)
	_on_stamina_changed(GameManager.stamina, GameManager.stamina_max)
	player.oxygen_changed.connect(_on_oxygen_changed)
	player.interact_prompt.connect(_on_prompt)
	player.photo_result.connect(_on_photo_result)


## Shows the jet ski's prompts ("Dive here", "Moor the jet ski").
func bind_vehicle(vehicle: Node) -> void:
	_set_diving(false)
	if not vehicle.interact_prompt.is_connected(_on_prompt):
		vehicle.interact_prompt.connect(_on_prompt)


## Khem has his phone up: the phone is all there is to read.
func set_camera_mode(on: bool, page := "camera") -> void:
	_camera_overlay.set_active(on, page)
	_hide_chrome(on)


## Everything but conversations and fades, for scenes the player only watches.
func set_chrome(on: bool) -> void:
	_hide_chrome(not on)
	_toast.visible = on


func _hide_chrome(on: bool) -> void:
	_hidden = on
	for part: Control in [_goal_box, _facts, _corner, _bag, _keys]:
		part.visible = not on
	_prompt.visible = not on and _prompt.get_child_count() > 0
	_set_diving(_diving)


func set_camera_selfie(on: bool) -> void:
	_camera_overlay.set_selfie(on)


## Plays a conversation and returns the index of the answer, or -1. Khem stands
## still for as long as it is open.
func play(script: Array[Dictionary], answers := PackedStringArray()) -> int:
	var listener := _player
	if is_instance_valid(listener):
		listener.set("talking", true)
	_on_prompt("")
	_bag.visible = false
	_keys.visible = false
	var picked: int = await conversation.play(script, answers)
	if not conversation.is_open:
		_bag.visible = not _hidden
		_keys.visible = not _hidden
		if is_instance_valid(listener):
			listener.set("talking", false)
	return picked


func is_talking() -> bool:
	return conversation.is_open


func sleep_transition() -> void:
	await fade_over(GameManager.sleep)
	show_toast("Day %d. Good morning!" % GameManager.day, UIKit.GOLD)


## Goes dark, does something nobody should see happen, and comes back.
func fade_over(action: Callable, hold := 0.4) -> void:
	var out := create_tween()
	out.tween_property(_fade, "color:a", 1.0, 0.6)
	await out.finished
	action.call()
	await get_tree().create_timer(hold).timeout
	var back := create_tween()
	back.tween_property(_fade, "color:a", 0.0, 0.8)
	await back.finished


# --- Help ----------------------------------------------------------------

func _open_help() -> void:
	_help.visible = true
	get_tree().paused = true
	Pointer.release()


func _close_help() -> void:
	_help.visible = false
	get_tree().paused = false
	Pointer.hold()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_H:
		if _help.visible:
			_close_help()
		else:
			_open_help()
		get_viewport().set_input_as_handled()
