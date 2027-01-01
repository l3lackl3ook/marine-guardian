class_name Pointer

## Who has the mouse: the game, for looking around, or the player, for menus.
## Without a window, or in a test, the real pointer is never taken.

static var may_grab := DisplayServer.get_name() != "headless"
static var _held := false


static func hold() -> void:
	_held = true
	if may_grab:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


static func release() -> void:
	_held = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## A browser or the system can take the pointer back at any time.
static func is_held() -> bool:
	return _held and (not may_grab or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
