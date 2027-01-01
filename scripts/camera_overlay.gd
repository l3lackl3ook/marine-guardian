extends CanvasLayer

## The keys that work while Khem holds his phone up. Everything else about the
## camera and the apps is on the phone's own screen.

const KEYS := {
	"camera": [["Left click", "Take the picture"], ["Wheel", "Zoom"], ["F", "Selfie"], ["Right click", "Put it away"]],
	"page": [["Left click", "Tap"], ["Wheel", "Scroll"], ["Right click", "Put it away"]],
}

var _bar: PanelContainer
var _mode := "camera"


func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func set_active(on: bool, mode: String = "camera") -> void:
	visible = on
	_mode = "camera" if mode == "camera" else "page"
	if on:
		_write()


func set_selfie(_on: bool) -> void:
	_write()


func _write() -> void:
	if _bar:
		_bar.queue_free()
	_bar = UIKit.panel(UIKit.box(Color(UIKit.RAISED, 0.78), 20, Color.TRANSPARENT, 0, 10))
	add_child(_bar)
	var line := UIKit.row(26)
	for key: Array in KEYS[_mode]:
		line.add_child(UIKit.key_hint(key[0], key[1]))
	_bar.add_child(line)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.offset_left = 28
	_bar.offset_bottom = -28
