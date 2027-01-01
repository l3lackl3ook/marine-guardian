# tesana:custom-main-menu
extends Control

## Marine Mystery — the cozy Thai beach main menu.
## A living title screen: the poster art breathes under a warm sunset wash,
## layered sea waves roll along the bottom, frangipani petals drift down, and
## the buttons sit on driftwood-paper cards. All procedural — no new assets.

const TESANA_QUIT_URL := "https://tesana.ai/quit"
const FONT_PATH := "res://assets/fonts/fredoka_text.tres"

const PAPER := Color(0.99, 0.96, 0.89)
const PAPER_LINE := Color(0.84, 0.74, 0.56)
const INK := Color(0.18, 0.27, 0.32)
const INK_SOFT := Color(0.42, 0.48, 0.50)
const TEAL := Color(0.20, 0.55, 0.52)
const CORAL := Color(0.95, 0.51, 0.39)
const GOLD := Color(0.94, 0.72, 0.26)

const BG_CANDIDATES: PackedStringArray = [
	"res://assets/ui/title_poster.webp",
	"res://assets/ui/title_poster.png",
	"res://assets/textures/backgrounds/menu_background.png",
]
const CLICK_SFX_CANDIDATES: PackedStringArray = [
	"res://assets/audio/sfx/ui/ui_ui_click.mp3",
	"res://assets/audio/sfx/ui/ui_click.mp3",
]

var _font: Font
var _click_sfx_stream: AudioStream = null
var _wordmark: TextureRect = null
var _waves: Control
var _petals: Control
var _modal: Control = null
var _t := 0.0


## Rolling sea strips along the bottom edge.
class Waves:
	extends Control
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var layers := [
			[Color(0.16, 0.42, 0.47, 0.55), 46.0, 0.9, 0.0],
			[Color(0.20, 0.55, 0.52, 0.65), 34.0, 1.3, 2.1],
			[Color(0.30, 0.66, 0.61, 0.80), 24.0, 1.7, 4.2],
		]
		for lay in layers:
			var col: Color = lay[0]
			var amp: float = lay[1]
			var speed: float = lay[2]
			var phase: float = lay[3]
			var pts := PackedVector2Array()
			var n := 40
			for i in n + 1:
				var x := size.x * i / n
				var y := size.y - 30.0 - amp * (0.5 + 0.5 * sin(x * 0.008 + t * speed + phase)) - amp * 0.8
				pts.append(Vector2(x, y))
			pts.append(Vector2(size.x, size.y))
			pts.append(Vector2(0, size.y))
			draw_colored_polygon(pts, col)


## Drifting frangipani petals.
class Petals:
	extends Control
	var t := 0.0
	var seeds: Array = []

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 20260705
		for i in 16:
			seeds.append([rng.randf(), rng.randf(), rng.randf_range(0.4, 1.0), rng.randf_range(0.5, 1.4)])

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		for s in seeds:
			var sx: float = s[0]
			var sy: float = s[1]
			var scale_f: float = s[2]
			var spd: float = s[3]
			var y := fposmod(sy * size.y + t * 28.0 * spd, size.y + 60.0) - 30.0
			var x := sx * size.x + sin(t * 0.8 * spd + sx * 12.0) * 46.0
			var a := 0.35 + 0.25 * sin(t * spd + sx * 9.0)
			var c := Color(1.0, 0.95, 0.88, clampf(a, 0.15, 0.6))
			var r := 5.0 * scale_f
			for k in 5:
				var ang := TAU * k / 5.0 + t * 0.6 * spd
				draw_circle(Vector2(x, y) + Vector2(cos(ang), sin(ang)) * r * 0.9, r * 0.62, c)
			draw_circle(Vector2(x, y), r * 0.4, Color(GOLD, clampf(a + 0.1, 0.2, 0.7)))


func _ready() -> void:
	Pointer.release()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH)
	var sfx_path := _first_existing(CLICK_SFX_CANDIDATES)
	if sfx_path != "":
		_click_sfx_stream = load(sfx_path) as AudioStream

	_build_background()
	_waves = Waves.new()
	_waves.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_waves)
	_waves.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_waves.offset_top = -170
	_petals = Petals.new()
	_petals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_petals)
	_petals.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_wordmark()
	_build_buttons()
	_build_footer()


func _process(delta: float) -> void:
	_t += delta
	if _wordmark:
		_wordmark.position.y = 60.0 + sin(_t * 1.1) * 7.0


func _first_existing(paths: PackedStringArray) -> String:
	for p in paths:
		if ResourceLoader.exists(p):
			return p
	return ""


func _build_background() -> void:
	var bg_path := _first_existing(BG_CANDIDATES)
	if bg_path != "":
		var bg := TextureRect.new()
		bg.texture = load(bg_path)
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		var solid := ColorRect.new()
		solid.color = Color(0.09, 0.22, 0.27)
		solid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(solid)
		solid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Warm golden-hour wash + gentle dark vignette for button legibility.
	var wash := ColorRect.new()
	wash.color = Color(0.98, 0.72, 0.35, 0.10)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vignette := ColorRect.new()
	vignette.color = Color(0.03, 0.08, 0.10, 0.30)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vignette)
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_wordmark() -> void:
	if not ResourceLoader.exists("res://assets/ui/wordmark_title.png"):
		var t := Label.new()
		t.text = "Marine Mystery"
		if _font:
			t.add_theme_font_override("font", _font)
		t.add_theme_font_size_override("font_size", 72)
		t.add_theme_color_override("font_color", PAPER)
		t.add_theme_color_override("font_outline_color", Color(0.1, 0.25, 0.28))
		t.add_theme_constant_override("outline_size", 10)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(t)
		t.anchor_left = 0.5
		t.anchor_right = 0.5
		t.offset_left = -450
		t.offset_right = 450
		t.offset_top = 90
		t.offset_bottom = 200
		return
	_wordmark = TextureRect.new()
	_wordmark.texture = load("res://assets/ui/wordmark_title.png")
	_wordmark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_wordmark.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_wordmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wordmark)
	_wordmark.anchor_left = 0.5
	_wordmark.anchor_right = 0.5
	_wordmark.anchor_top = 0.0
	_wordmark.anchor_bottom = 0.0
	_wordmark.offset_left = -430
	_wordmark.offset_right = 430
	_wordmark.offset_top = 60
	_wordmark.offset_bottom = 340


func _menu_button(text: String, kind: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(340, 62)
	b.focus_mode = Control.FOCUS_NONE
	if _font:
		b.add_theme_font_override("font", _font)
		b.add_theme_font_size_override("font_size", 25)
	var bg: Color
	var fg: Color
	match kind:
		"accent":
			bg = GOLD
			fg = Color(0.30, 0.21, 0.04)
		"soft":
			bg = Color(PAPER.r, PAPER.g, PAPER.b, 0.92)
			fg = INK
		_:
			bg = TEAL
			fg = Color(0.96, 0.99, 0.97)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(2)
	sb.border_color = Color(1, 1, 1, 0.25)
	sb.shadow_color = Color(0, 0, 0, 0.30)
	sb.shadow_size = 8
	b.add_theme_stylebox_override("normal", sb)
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = bg.lightened(0.10)
	hov.shadow_size = 12
	b.add_theme_stylebox_override("hover", hov)
	var prs := sb.duplicate() as StyleBoxFlat
	prs.bg_color = bg.darkened(0.10)
	b.add_theme_stylebox_override("pressed", prs)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, fg)
	b.mouse_entered.connect(func():
		var tw := create_tween()
		tw.tween_property(b, "scale", Vector2(1.045, 1.045), 0.09)
		b.pivot_offset = b.size * 0.5)
	b.mouse_exited.connect(func():
		var tw := create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.09))
	return b


func _build_buttons() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	center.add_child(vbox)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 250)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(spacer)

	var saved := SaveFile.exists()
	if saved:
		var resume := _menu_button("Continue", "accent")
		resume.name = "Continue"
		resume.pressed.connect(func():
			_play_click_sfx()
			GameManager.continue_game())
		vbox.add_child(resume)
	var play := _menu_button("New Journey" if saved else "Start the Journey", "primary" if saved else "accent")
	play.name = "NewGame"
	play.pressed.connect(func():
		_play_click_sfx()
		if saved:
			_ask_to_replace()
		else:
			GameManager.new_game())
	vbox.add_child(play)

	var how := _menu_button("How to Play", "primary")
	how.pressed.connect(func():
		_play_click_sfx()
		_open_howto())
	vbox.add_child(how)

	var settings := _menu_button("Settings", "soft")
	settings.pressed.connect(func():
		_play_click_sfx()
		_open_settings())
	vbox.add_child(settings)

	var quit := _menu_button("Quit", "soft")
	quit.pressed.connect(func():
		_play_click_sfx()
		_quit_to_tesana())
	vbox.add_child(quit)


func _build_footer() -> void:
	var f := Label.new()
	f.text = "Banhad Bay Research Team  ·  Vol. 1 — Andaman Coast"
	if _font:
		f.add_theme_font_override("font", _font)
	f.add_theme_font_size_override("font_size", 16)
	f.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	f.add_theme_color_override("font_outline_color", Color(0.08, 0.2, 0.22, 0.8))
	f.add_theme_constant_override("outline_size", 4)
	f.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(f)
	f.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	f.offset_top = -42
	f.offset_bottom = -14
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE


# ---- Modals ----------------------------------------------------------------

func _open_modal() -> Array:
	_close_modal()
	_modal = Control.new()
	add_child(_modal)
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.06, 0.07, 0.6)
	_modal.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	_modal.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UIKit.GLASS, 0.96)
	sb.set_corner_radius_all(28)
	sb.set_border_width_all(2)
	sb.border_color = UIKit.LINE
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 18
	panel.add_theme_stylebox_override("panel", sb)
	cc.add_child(panel)
	var m := MarginContainer.new()
	for s in ["margin_left", "margin_right"]:
		m.add_theme_constant_override(s, 34)
	for s in ["margin_top", "margin_bottom"]:
		m.add_theme_constant_override(s, 26)
	panel.add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	m.add_child(vb)
	return [_modal, vb]


func _close_modal() -> void:
	if _modal and is_instance_valid(_modal):
		_modal.queue_free()
	_modal = null


func _modal_label(text: String, sz: int, col: Color = UIKit.TEXT) -> Label:
	var l := Label.new()
	l.text = text
	if _font:
		l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _open_settings() -> void:
	var made := _open_modal()
	var vb := made[1] as VBoxContainer
	var title := _modal_label("Settings", 32, UIKit.TEAL_LIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	vb.add_child(SettingsForm.new())
	_modal_button(vb, "Back", "soft", _close_modal)


func _ask_to_replace() -> void:
	var made := _open_modal()
	var vb := made[1] as VBoxContainer
	var title := _modal_label("Start again?", 32, UIKit.TEAL_LIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var body := _modal_label("Your saved journey will be replaced.", 21, UIKit.TEXT_SOFT)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(body)
	_modal_button(vb, "Start a new journey", "accent", GameManager.new_game).name = "Replace"
	_modal_button(vb, "Keep my journey", "soft", _close_modal)


func _modal_button(into: Control, words: String, kind: String, action: Callable) -> Button:
	var button := _menu_button(words, kind)
	button.custom_minimum_size = Vector2(300, 56)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func():
		_play_click_sfx()
		action.call())
	into.add_child(button)
	return button


func _open_howto() -> void:
	var made := _open_modal()
	var vb := made[1] as VBoxContainer
	var title := _modal_label("How to Play", 32, UIKit.TEAL_LIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	vb.add_child(HowTo.new())
	_modal_button(vb, "Got it!", "accent", _close_modal)


# ---- Actions ---------------------------------------------------------------

func _quit_to_tesana() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.get_interface("location").assign("https://maythas.tech/#case-marine-guardian")
	else:
		get_tree().quit()


func _play_click_sfx() -> void:
	if _click_sfx_stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = _click_sfx_stream
	p.volume_db = -4.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
