class_name PhoneApps
extends Control

## Everything on Khem's phone except the camera: the home screen, the map, the
## journal, calls and the phone case. It is drawn inside the phone's own screen,
## so all sizes are phone pixels.

## A home tile that leaves the phone's own pages was tapped.
signal opened(app: String)
## Khem reached somebody who has something to say about the story.
signal answered(contact: Dictionary)
signal case_picked(body: Color, edge: Color)

const TILES := [
	["Map", "map", Color(0.17, 0.52, 0.62)], ["Journal", "journal", Color(0.82, 0.56, 0.17)],
	["Camera", "photo", Color(0.16, 0.47, 0.45)], ["Species", "fish", Color(0.20, 0.45, 0.72)],
	["Calls", "call", Color(0.28, 0.60, 0.36)], ["Settings", "settings", Color(0.42, 0.46, 0.52)],
]
const CASES := [
	["Deep sea", Color(0.055, 0.11, 0.22), Color(0.80, 0.66, 0.34)],
	["Driftwood", Color(0.42, 0.29, 0.19), Color(0.86, 0.76, 0.58)],
	["Coral", Color(0.78, 0.33, 0.27), Color(0.97, 0.86, 0.76)],
]
const RING_TIME := 1.4

var _pages := {}
var _goal_cards: Array[Dictionary] = []
var _clues: VBoxContainer
var _favours: VBoxContainer
var _contacts: VBoxContainer
var _call: Control
var _open_clue := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var paper := UIKit.panel(UIKit.box(UIKit.GLASS, 0))
	add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_home()
	_build_map()
	_build_journal()
	_build_calls()
	_build_settings()
	Story.changed.connect(_refresh)
	GameManager.contacts_changed.connect(_refresh)
	_refresh()


func has_page(page: String) -> bool:
	return _pages.has(page)


func show_page(page: String) -> void:
	_end_call()
	for id: String in _pages:
		_pages[id].visible = id == page
	if page == "journal" and not Story.clues.is_empty():
		_open_clue = Story.clues.back()
	_refresh()


# --- Pages ---------------------------------------------------------------

func _build_home() -> void:
	var page := _page("home", "")
	page.add_child(_goal_card())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(grid)
	for tile: Array in TILES:
		grid.add_child(_tile(tile[0], tile[1], tile[2]))


func _tile(words: String, icon: String, colour: Color) -> Button:
	var button := Button.new()
	button.name = words
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for state: String in ["normal", "hover", "pressed"]:
		var tone: Color = {"normal": colour, "hover": colour.lightened(0.10), "pressed": colour.darkened(0.12)}[state]
		button.add_theme_stylebox_override(state, UIKit.box(tone, 26))
	var column := UIKit.column(8)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	button.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art := UIKit.glyph(icon, 68)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(art)
	var title := UIKit.label(words, 25, UIKit.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	button.pressed.connect(func() -> void:
		var app := words.to_lower()
		if has_page(app):
			show_page(app)
		opened.emit(app))
	return button


func _build_map() -> void:
	var page := _page("map", "Banhad Bay")
	var frame := UIKit.panel(UIKit.box(Color(0.46, 0.75, 0.82), 20, UIKit.LINE, 3, 3))
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var map := PhoneMap.new()
	frame.add_child(map)
	var views := UIKit.row(12)
	for view: String in PhoneMap.VIEWS:
		var button := UIKit.button(view, "soft", 22, 48)
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void: map.view = view)
		views.add_child(button)
	page.add_child(views)
	page.add_child(frame)
	page.add_child(_goal_card())


func _build_journal() -> void:
	var page := _page("journal", "Journal")
	page.add_child(_goal_card())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	var list := UIKit.column(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	list.add_child(UIKit.label("Clues", 22, UIKit.TEAL_LIGHT))
	_clues = UIKit.column(8)
	list.add_child(_clues)
	list.add_child(UIKit.label("Favours", 22, UIKit.TEAL_LIGHT))
	_favours = UIKit.column(8)
	list.add_child(_favours)


func _build_calls() -> void:
	var page := _page("calls", "Calls")
	_contacts = UIKit.column(10)
	page.add_child(_contacts)


func _build_settings() -> void:
	var page := _page("settings", "Phone")
	page.add_child(UIKit.label("Phone case", 22, UIKit.TEAL_LIGHT))
	for option: Array in CASES:
		var button := FittedButton.new()
		button.focus_mode = Control.FOCUS_NONE
		for state: String in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, UIKit.box(UIKit.RAISED if state == "normal" else UIKit.RAISED.lightened(0.08), 18, UIKit.LINE, 2))
		var line := UIKit.row(12)
		var words := UIKit.label(option[0], 24)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(words)
		var swatch := UIKit.panel(UIKit.box(option[1], 12, option[2], 4))
		swatch.custom_minimum_size = Vector2(56, 40)
		line.add_child(swatch)
		button.fit(UIKit.pad(line, 18, 10, 14, 10))
		button.pressed.connect(func() -> void: case_picked.emit(option[1], option[2]))
		page.add_child(button)
	page.add_child(UIKit.label("Game", 22, UIKit.TEAL_LIGHT))
	var more := UIKit.button("Sound, mouse and motion", "primary", 24, 62)
	more.focus_mode = Control.FOCUS_NONE
	more.pressed.connect(func() -> void: opened.emit("game settings"))
	page.add_child(more)


## A page below the status bar. All but the home page have a way back.
func _page(id: String, title: String) -> VBoxContainer:
	var page := UIKit.column(12)
	var holder := UIKit.pad(page, 18, 54, 18, 22)
	add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.visible = false
	_pages[id] = holder
	if title != "":
		var head := UIKit.row(6)
		var back := Button.new()
		back.name = "Back"
		back.focus_mode = Control.FOCUS_NONE
		back.custom_minimum_size = Vector2(48, 48)
		for state: String in ["normal", "hover", "pressed"]:
			back.add_theme_stylebox_override(state, UIKit.box(UIKit.RAISED if state != "normal" else Color.TRANSPARENT, 24))
		var arrow := UIKit.glyph("back", 34, UIKit.TEAL_LIGHT)
		back.add_child(arrow)
		arrow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		back.pressed.connect(show_page.bind("home"))
		head.add_child(back)
		var words := UIKit.label(title, 32, UIKit.TEXT)
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(words)
		page.add_child(head)
	return page


## Where the story stands. Shown on every page that helps the player go on.
func _goal_card() -> PanelContainer:
	var style := UIKit.box(UIKit.RAISED, 20, UIKit.GOLD, 0, 16)
	style.border_width_left = 7
	var card := UIKit.panel(style)
	var column := UIKit.column(2)
	card.add_child(column)
	var chapter := UIKit.label("", 19, UIKit.GOLD.lightened(0.2), true)
	var goal := UIKit.label("", 25, UIKit.TEXT, true)
	var hint := UIKit.label("", 19, Color(0.72, 0.86, 0.85), true)
	for line: Label in [chapter, goal, hint]:
		column.add_child(line)
	_goal_cards.append({"chapter": chapter, "goal": goal, "hint": hint})
	return card


# --- Content -------------------------------------------------------------

func _refresh() -> void:
	for card in _goal_cards:
		card["chapter"].text = Story.chapter_title()
		card["goal"].text = Story.goal()
		card["hint"].text = Story.current().get("hint", "")
		card["hint"].visible = card["hint"].text != ""
	_list_clues()
	_list_favours()
	_list_contacts()


func _list_clues() -> void:
	_empty(_clues)
	if Story.clues.is_empty():
		_clues.add_child(UIKit.label("Nothing yet. Notes about the case appear here.", 20, UIKit.TEXT_SOFT, true))
	for i in range(Story.clues.size() - 1, -1, -1):
		var id := Story.clues[i]
		var clue: Dictionary = StoryTable.CLUES[id]
		var card := _card(clue["icon"], clue["title"], clue["text"] if id == _open_clue else "", UIKit.GOLD.darkened(0.12))
		card.pressed.connect(func() -> void:
			_open_clue = "" if _open_clue == id else id
			_list_clues())
		_clues.add_child(card)


func _list_favours() -> void:
	_empty(_favours)
	if Story.side.is_empty():
		_favours.add_child(UIKit.label("People ask favours of their friends. Talk to them more than once.", 20, UIKit.TEXT_SOFT, true))
	for id: String in Story.side:
		var done := Story.is_side_done(id)
		var quest: Dictionary = StoryTable.SIDE[id]
		_favours.add_child(_card("check" if done else "heart", quest["title"], "" if done else Story.side_goal(id),
			UIKit.TEXT_SOFT if done else UIKit.CORAL))


## An icon, a title, and optionally the note under it. It grows with the note.
func _card(icon: String, title: String, note: String, colour: Color) -> Button:
	var card := FittedButton.new()
	card.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed"]:
		card.add_theme_stylebox_override(state, UIKit.box(UIKit.RAISED, 16, colour if state == "hover" else UIKit.LINE, 2))
	var column := UIKit.column(6)
	var head := UIKit.row(12)
	head.add_child(UIKit.badge(icon, 46, colour))
	var words := UIKit.label(title, 23, UIKit.TEXT, true)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(words)
	column.add_child(head)
	if note != "":
		column.add_child(UIKit.label(note, 21, UIKit.TEXT_SOFT, true))
	card.fit(UIKit.pad(column, 12, 10, 12, 10))
	return card


## A button as tall as what is written on it.
class FittedButton:
	extends Button

	func fit(content: Control) -> void:
		add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.minimum_size_changed.connect(func() -> void: custom_minimum_size.y = content.get_combined_minimum_size().y)
		custom_minimum_size.y = content.get_combined_minimum_size().y


func _list_contacts() -> void:
	_empty(_contacts)
	for contact: Dictionary in GameManager.contacts:
		var button := FittedButton.new()
		button.name = "Call_" + contact["id"]
		button.focus_mode = Control.FOCUS_NONE
		var waiting := Story.answers_by_phone(contact["id"])
		for state: String in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, UIKit.box(UIKit.RAISED if state == "normal" else UIKit.RAISED.lightened(0.08), 18,
				UIKit.GOLD if waiting else UIKit.LINE, 4 if waiting else 2))
		var line := UIKit.row(14)
		line.add_child(UIKit.portrait(contact["id"], contact["name"], 64))
		var names := UIKit.column(-2)
		names.alignment = BoxContainer.ALIGNMENT_CENTER
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		names.add_child(UIKit.label(contact["name"], 25))
		names.add_child(UIKit.label(contact["title"], 19, UIKit.TEXT_SOFT))
		line.add_child(names)
		line.add_child(UIKit.badge("call", 46, Color(0.28, 0.60, 0.36)))
		button.fit(UIKit.pad(line, 12, 8, 12, 8))
		button.pressed.connect(_ring.bind(contact))
		_contacts.add_child(button)


func _empty(list: Control) -> void:
	for old in list.get_children():
		list.remove_child(old)
		old.queue_free()


# --- A call --------------------------------------------------------------

func _ring(contact: Dictionary) -> void:
	_end_call()
	_call = UIKit.panel(UIKit.box(UIKit.RAISED, 0))
	add_child(_call)
	_call.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := UIKit.column(16)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	_call.add_child(UIKit.pad(column, 28, 60, 28, 40))
	column.add_child(UIKit.portrait(contact["id"], contact["name"], 200))
	var called := UIKit.label(contact["name"], 36, UIKit.TEXT)
	called.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(called)
	var words := UIKit.label("Ringing", 24, Color(0.72, 0.86, 0.85), true)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.custom_minimum_size.y = 150
	column.add_child(words)
	var over := _call_button("Come over", "primary")
	over.visible = false
	column.add_child(over)
	var end := _call_button("Hang up", "danger")
	end.pressed.connect(_end_call)
	column.add_child(end)

	var this_call := _call
	await get_tree().create_timer(RING_TIME).timeout
	if _call != this_call or not is_instance_valid(this_call):
		return
	if Story.answers_by_phone(contact["id"]):
		_end_call()
		answered.emit(contact)
		return
	words.text = "\"%s\"" % contact["line"]
	for person in get_tree().get_nodes_in_group("npc"):
		if person.has_method("come_over") and person.npc_id == contact["id"]:
			over.visible = true
			over.pressed.connect(func() -> void:
				person.come_over()
				words.text = "\"On my way!\""
				over.disabled = true)


func _call_button(words: String, kind: String) -> Button:
	var button := UIKit.button(words, kind, 25, 64)
	button.focus_mode = Control.FOCUS_NONE
	return button


func _end_call() -> void:
	if is_instance_valid(_call):
		_call.queue_free()
	_call = null
