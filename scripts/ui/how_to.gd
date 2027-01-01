class_name HowTo
extends HBoxContainer

## The keys of the game, in two columns. The main menu and the H key show it.

const COLUMNS := [
	{"On land": [["W A S D", "Walk"], ["Shift", "Run"], ["Space", "Jump"], ["Z", "Dash"], ["E", "Talk, use, sit, pet"], ["V", "Diving suit on or off"]],
		"On the jet ski": [["W / S", "Throttle"], ["A / D", "Steer"], ["E", "Dive, or step off at the pier"]]},
	{"Under water": [["W A S D", "Swim"], ["Space / Ctrl", "Up / down"], ["E", "Use, or climb out"]],
		"Phone and bag": [["Right click", "Raise the phone"], ["Left click", "Take the picture"], ["M", "Map and journal"], ["C", "Species album"], ["I", "Bag"], ["Esc", "Pause"]]},
]


func _ready() -> void:
	add_theme_constant_override("separation", 44)
	for groups: Dictionary in COLUMNS:
		var column := UIKit.column(8)
		for title: String in groups:
			column.add_child(UIKit.title(title, 23, UIKit.TEAL_LIGHT))
			for key: Array in groups[title]:
				column.add_child(_line(key[0], key[1]))
		add_child(column)


func _line(key: String, does: String) -> HBoxContainer:
	var line := UIKit.row(14)
	var cap := UIKit.panel(UIKit.box(UIKit.RAISED, 9, UIKit.LINE, 2, 4))
	cap.custom_minimum_size.x = 128
	var words := UIKit.label(key, 19)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(words)
	line.add_child(cap)
	line.add_child(UIKit.label(does, 20, UIKit.TEXT_SOFT))
	return line
