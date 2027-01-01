class_name SettingsForm
extends VBoxContainer

## The controls for Settings. The main menu and the pause menu show the same form.

const VOLUMES := {"master": "All sound", "music": "Music", "effects": "Effects"}


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	for key: String in VOLUMES:
		_slider(VOLUMES[key], Settings.volume[key], 0.0, 1.0,
			func(value: float) -> void: Settings.set_volume(key, value))
	_slider("Mouse speed", Settings.mouse, 0.2, 3.0,
		func(value: float) -> void: Settings.set_option("mouse", value))
	_switch("Invert up and down", "invert_y")
	_switch("Less motion", "reduced_motion")


func _slider(words: String, value: float, low: float, high: float, apply: Callable) -> void:
	var line := UIKit.row(18)
	var title := UIKit.label(words, 22)
	title.custom_minimum_size.x = 170
	line.add_child(title)
	var slider := HSlider.new()
	slider.name = words.to_pascal_case()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.01
	slider.value = value
	slider.custom_minimum_size = Vector2(260, 34)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var track := UIKit.box(UIKit.RAISED.lightened(0.08), 5)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	var filled := UIKit.box(UIKit.TEAL, 5)
	filled.content_margin_top = 5
	filled.content_margin_bottom = 5
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)
	line.add_child(slider)
	var amount := UIKit.label("", 20, UIKit.TEXT_SOFT)
	amount.custom_minimum_size.x = 64
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(amount)
	var show := func(now: float) -> void: amount.text = "%d%%" % roundi(now * 100.0)
	show.call(value)
	slider.value_changed.connect(func(now: float) -> void:
		show.call(now)
		apply.call(now))
	add_child(line)


func _switch(words: String, option: String) -> void:
	var line := UIKit.row(18)
	var title := UIKit.label(words, 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	var button := UIKit.button("", "soft", 20, 44.0)
	button.name = option.to_pascal_case()
	button.toggle_mode = true
	button.custom_minimum_size.x = 96
	button.button_pressed = Settings.get(option)
	var show := func(on: bool) -> void:
		button.text = "On" if on else "Off"
		for state: String in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, UIKit.box(UIKit.TEAL if on else UIKit.RAISED, 14, UIKit.TEAL if on else UIKit.LINE, 2))
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(state, UIKit.TEXT if on else UIKit.TEXT_SOFT)
	show.call(button.button_pressed)
	button.toggled.connect(func(on: bool) -> void:
		show.call(on)
		Settings.set_option(option, on))
	line.add_child(button)
	add_child(line)
