class_name PhoneProp
extends Node3D

## Khem's smartphone — now a fully DIEGETIC device. The screen is a real
## SubViewport: a lens Camera3D renders the world onto the screen mesh, and
## every bit of camera UI (status bar, detection brackets, zoom, photo
## results) is drawn INSIDE that screen. PhoneApps draws all other pages.
## Nothing floats over the main view — you look at the phone in Khem's hands.
##
## Local space (held landscape):
##   +X = right edge   +Y = up   +Z = screen side (faces the holder)
##
## Player-facing API:
##   activate(mode)            — "camera", or a page of PhoneApps
##   deactivate()              — screen off
##   set_selfie(on)            — front lens (shows Khem's face on screen)
##   set_zoom01(v)             — back-lens zoom 0..1
##   get_lens() -> Camera3D    — for detection / capture math
##   vp_size() -> Vector2      — screen pixels
##   update_detections(items)  — [{pos(px), size, name, known, lock}, ...]
##   show_result(d)            — photo result banner (real names, no "???")
##   screen_to_pixel(local) / push_screen_input(px, pressed) — map taps

var CASE_COLOR := Color(0.055, 0.11, 0.22)   # deep navy glass body (Ocean Link)
var CASE_EDGE := Color(0.80, 0.66, 0.34)     # brushed gold frame
const LENS_COLOR := Color(0.08, 0.10, 0.16)

# PORTRAIT phone (Samsung Galaxy S24 Ultra style).
const W := 0.088          # width (slightly wider)
const H := 0.178          # height
const D := 0.009
const SCREEN_W := W * 0.94
const SCREEN_H := H * 0.96
const VP_W := 440
const VP_H := 910

## A tile, a call or a button that needs more than the phone.
signal app_selected(app_id: String)
signal call_answered(contact: Dictionary)

var _vp: SubViewport
var _lens: Camera3D
var _chrome: Control          # camera-app chrome (draw-based)
var _apps: PhoneApps
var _status: Control
var _ripples: Control
var _mesh_root: Node3D
var _screen_mat: StandardMaterial3D

var _mode := ""               # "", "camera", "map"
var _selfie := false
var _selfie_target := Vector3.ZERO   # world pos of Khem's face (front-lens aim)
var _has_selfie_target := false
var _zoom01 := 0.27
var _detections: Array = []
var _card: PanelContainer
var _result_t := 0.0


static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "PhoneProp"
	root.set_script(load("res://scripts/phone_prop.gd"))
	return root


class Chrome:
	extends Control
	var phone: Node = null

	func _draw() -> void:
		if phone:
			phone._draw_camera_ui(self)


## Time on the left, count and battery on the right, clear of the front lens.
class StatusBar:
	extends Control
	var on_photo := false

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var ink := UIKit.TEXT if on_photo else UIKit.TEXT
		if on_photo:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.05, 0.06, 0.42))
		draw_string(UIKit.FONT, Vector2(20, 32), GameManager.hour_string(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)
		var count := "%d/%d species" % [GameManager.discovered_count(), GameManager.total_species()]
		draw_string(UIKit.FONT, Vector2(size.x - 218, 32), count, HORIZONTAL_ALIGNMENT_RIGHT, 158, 20, ink)
		var cell := Rect2(size.x - 48, 16, 28, 15)
		draw_rect(cell, ink, false, 2.0)
		draw_rect(Rect2(cell.end.x + 2, 20, 3, 7), ink)
		var charge := clampf(1.0 - GameManager.time_of_day / 26.0, 0.2, 1.0)
		draw_rect(Rect2(cell.position + Vector2(3, 3), Vector2(22.0 * charge, 9)), ink)


class Ripples:
	extends Control
	var items: Array = []

	func _process(delta: float) -> void:
		if items.is_empty():
			return
		for r in items:
			r[1] += delta
		items = items.filter(func(r): return r[1] < 0.45)
		queue_redraw()

	func _draw() -> void:
		for r in items:
			var t: float = r[1] / 0.45
			draw_arc(r[0], 6.0 + 30.0 * t, 0, TAU, 24, Color(1, 1, 1, 0.55 * (1.0 - t)), 2.5)


func _ready() -> void:
	_mesh_root = Node3D.new()
	add_child(_mesh_root)
	_build_meshes()
	_build_screen()


# ---- 3D body ---------------------------------------------------------------

func _mat(col: Color, rough: float = 0.55, metal: float = 0.0, emis: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emis > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emis
	return m


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	_mesh_root.add_child(mi)
	return mi


func _cyl(radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees.x = 90.0
	_mesh_root.add_child(mi)
	return mi

func _rounded_rect(w: float, h: float, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var hw := w * 0.5
	var hh := h * 0.5
	for i in range(0, 91, 15):
		var a = deg_to_rad(i)
		pts.append(Vector2(hw - radius + sin(a)*radius, hh - radius + cos(a)*radius))
	for i in range(90, 181, 15):
		var a = deg_to_rad(i)
		pts.append(Vector2(hw - radius + sin(a)*radius, -hh + radius + cos(a)*radius))
	for i in range(180, 271, 15):
		var a = deg_to_rad(i)
		pts.append(Vector2(-hw + radius + sin(a)*radius, -hh + radius + cos(a)*radius))
	for i in range(270, 361, 15):
		var a = deg_to_rad(i)
		pts.append(Vector2(-hw + radius + sin(a)*radius, hh - radius + cos(a)*radius))
	return pts

func _rounded_box(w: float, h: float, d: float, r: float, pos: Vector3, mat: Material) -> CSGPolygon3D:
	var csg = CSGPolygon3D.new()
	csg.polygon = _rounded_rect(w, h, r)
	csg.mode = CSGPolygon3D.MODE_DEPTH
	csg.depth = d
	if mat != null:
		csg.material_override = mat
	csg.position = pos - Vector3(0, 0, d * 0.5)
	_mesh_root.add_child(csg)
	return csg

func _build_body() -> void:
	# Main body — Samsung style sharp slab
	_box(Vector3(W, H, D), Vector3.ZERO, _mat(CASE_COLOR, 0.3, 0.2))
	# Metal frame (sharp edges)
	_box(Vector3(W + 0.001, H + 0.001, D * 0.8), Vector3.ZERO, _mat(CASE_EDGE, 0.2, 0.85))
	# Volume rocker (left edge)
	_box(Vector3(0.001, 0.024, 0.003), Vector3(-W * 0.5 - 0.0005, H * 0.18, 0.0), _mat(CASE_EDGE, 0.3, 0.7))
	# Power button (left edge below volume on Samsung)
	_box(Vector3(0.001, 0.012, 0.003), Vector3(-W * 0.5 - 0.0005, H * 0.08, 0.0), _mat(CASE_EDGE, 0.3, 0.7))


func _build_camera_island() -> void:
	var z := -D * 0.5
	# Add a slight camera bump to create visual depth (layers)
	_box(Vector3(0.032, 0.048, 0.002), Vector3(-W * 0.25, H * 0.32, z - 0.001), _mat(CASE_EDGE, 0.2, 0.7))
	# Samsung style lenses on top of the bump
	for i in 3:
		var y := H * 0.38 - 0.025 * i
		var x := -W * 0.32
		_cyl(0.007, 0.002, Vector3(x, y, z - 0.002), _mat(CASE_EDGE, 0.2, 0.7))
		_cyl(0.005, 0.003, Vector3(x, y, z - 0.003), _mat(LENS_COLOR, 0.05, 0.5))
	# Flash and small sensor next to them
	_cyl(0.002, 0.002, Vector3(-W * 0.18, H * 0.32, z - 0.002), _mat(Color(1, 0.98, 0.9), 0.2, 0.0, 0.4))
	_cyl(0.003, 0.002, Vector3(-W * 0.18, H * 0.24, z - 0.002), _mat(LENS_COLOR, 0.1, 0.3))


func _build_charm() -> void:
	pass  # Removed — no dangling accessories on a modern phone


# ---- Diegetic screen (SubViewport + lens) -----------------------------------

func _build_meshes() -> void:
	for c in _mesh_root.get_children():
		c.queue_free()
	
	# A phone is a flat glass slab with a live screen: a code-built body keeps
	# the screen on an exact flat plane (no model/screen mismatch) and stays
	# low-poly for web. (The imported mesh warped the screen and clipped it.)
	_build_body()
	_build_camera_island()
	
	# Glass screen face — dark, flush with the front, flat edges
	var screen_mat := _mat(Color(0.02, 0.02, 0.03), 0.08, 0.0)
	_box(Vector3(W * 0.96, H * 0.98, 0.001), Vector3(0, 0, D * 0.5 + 0.0005), screen_mat)
	# Front selfie lens (Samsung style punch-hole, pushed high up)
	_cyl(0.0025, 0.0012, Vector3(0, H * 0.45, D * 0.5 + 0.0015), _mat(LENS_COLOR, 0.1, 0.4))

func _build_screen() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(VP_W, VP_H)
	_vp.own_world_3d = false          # the lens films the REAL game world
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)

	_lens = Camera3D.new()
	_lens.near = 0.06
	_lens.far = 260.0
	_lens.fov = 50.0
	_vp.add_child(_lens)
	_lens.current = true

	# The live screen surface.
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(SCREEN_W, SCREEN_H)
	quad.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _vp.get_texture()
	quad.material_override = mat
	quad.position = Vector3(0, 0, D * 0.5 + 0.0016)
	add_child(quad)

	# In-screen UI layers (they render inside the SubViewport).
	_chrome = Chrome.new()
	_chrome.phone = self
	_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp.add_child(_chrome)
	_chrome.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chrome.visible = false

	_apps = PhoneApps.new()
	_apps.visible = false
	_apps.opened.connect(func(app: String) -> void: app_selected.emit(app))
	_apps.answered.connect(func(contact: Dictionary) -> void: call_answered.emit(contact))
	_apps.case_picked.connect(func(body: Color, edge: Color) -> void:
		CASE_COLOR = body
		CASE_EDGE = edge
		_build_meshes())
	_vp.add_child(_apps)

	_build_result_card()
	_status = StatusBar.new()
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp.add_child(_status)
	_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_status.offset_bottom = 46

	_ripples = Ripples.new()
	_ripples.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp.add_child(_ripples)
	_ripples.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# ---- Lifecycle --------------------------------------------------------------

func activate(mode: String) -> void:
	_mode = mode
	if mode != "camera":
		_selfie = false
	_detections = []
	_result_t = 0.0
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_chrome.visible = mode == "camera"
	_status.on_photo = mode == "camera"
	_apps.visible = mode != "camera"
	_vp.disable_3d = mode != "camera"
	if _apps.visible:
		_apps.show_page(mode)


func deactivate() -> void:
	_mode = ""
	_selfie = false
	_detections = []
	_result_t = 0.0
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


func set_selfie(on: bool) -> void:
	_selfie = on
	_detections = []


## Player feeds Khem's face position so the front lens frames his face.
func set_selfie_target(p: Vector3) -> void:
	_selfie_target = p
	_has_selfie_target = true


func set_zoom01(v: float) -> void:
	_zoom01 = clampf(v, 0.0, 1.0)


func get_lens() -> Camera3D:
	return _lens


func vp_size() -> Vector2:
	return Vector2(_vp.size) if _vp else Vector2(VP_W, VP_H)


func update_detections(items: Array) -> void:
	_detections = items


## Photo result — always the REAL species data, shown instantly on-screen.
## d = {id, new, name, latin, fact, bonus} or {} for an empty frame.
func show_result(d: Dictionary) -> void:
	_fill_result_card(d)
	_card.visible = true
	_result_t = 6.0 if d.has("id") else 1.8


func _process(delta: float) -> void:
	if _mode == "":
		return
	_result_t -= delta
	_card.visible = _mode == "camera" and _result_t > 0.0
	# Pin the lens to the phone body (position scales with the prop, the
	# lens basis must stay unscaled or the projection warps).
	var b := global_transform.basis.orthonormalized()
	_lens.cull_mask = PhoneHands.lens(_selfie)
	if _selfie and _mode == "camera":
		# Front lens sits just off the screen face and looks back at Khem's own
		# face (fed in by the player) so the screen shows a real selfie.
		var lens_pos := global_transform * Vector3(0, 0, D * 3.0)
		if _has_selfie_target and lens_pos.distance_to(_selfie_target) > 0.06:
			_lens.global_position = lens_pos
			_lens.look_at(_selfie_target, Vector3.UP)
		else:
			_lens.global_transform = Transform3D(b * Basis(Vector3.UP, PI), lens_pos)
		_lens.fov = 52.0
	else:
		_lens.global_transform = Transform3D(b, global_transform * Vector3(-W * 0.36, H * 0.22, -D))
		_lens.fov = lerpf(58.0, 28.0, _zoom01)
	if _chrome and _chrome.visible:
		_chrome.queue_redraw()


# ---- Camera-app chrome (drawn INSIDE the screen) ----------------------------

func _draw_camera_ui(c: Control) -> void:
	for found: Dictionary in _detections:
		_draw_bracket(c, found)
	if _selfie:
		return
	var centre := Vector2(VP_W, VP_H) * 0.5
	c.draw_line(centre - Vector2(13, 0), centre + Vector2(13, 0), Color(1, 1, 1, 0.8), 2.5)
	c.draw_line(centre - Vector2(0, 13), centre + Vector2(0, 13), Color(1, 1, 1, 0.8), 2.5)
	var foot := VP_H - 44.0
	c.draw_style_box(UIKit.box(Color(0.02, 0.05, 0.06, 0.5), 17), Rect2(centre.x - 92, foot - 17, 184, 34))
	c.draw_line(Vector2(centre.x - 74, foot), Vector2(centre.x + 20, foot), Color(1, 1, 1, 0.35), 4.0)
	c.draw_line(Vector2(centre.x - 74, foot), Vector2(centre.x - 74 + 94 * _zoom01, foot), UIKit.GOLD, 4.0)
	c.draw_string(UIKit.FONT, Vector2(centre.x + 34, foot + 7), "%.1fx" % (1.0 + _zoom01 * 1.1),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UIKit.TEXT)


func _draw_bracket(c: Control, found: Dictionary) -> void:
	var at: Vector2 = found["pos"]
	var half: float = maxf(float(found["size"]) * 0.5, 22.0)
	var locked: bool = found["lock"]
	var colour := UIKit.GOLD if locked else Color(1, 1, 1, 0.6)
	var arm := clampf(half * 0.45, 9.0, 22.0)
	for side: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var corner := at + side * half
		c.draw_line(corner, corner - Vector2(arm * side.x, 0), colour, 3.5 if locked else 2.0)
		c.draw_line(corner, corner - Vector2(0, arm * side.y), colour, 3.5 if locked else 2.0)
	var known: bool = found["known"]
	var words: String = found["name"] if known else "New!"
	var wide := UIKit.FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 24.0
	var tag := Rect2(clampf(at.x - wide * 0.5, 4.0, VP_W - wide - 4.0), at.y - half - 36.0, wide, 28.0)
	if tag.position.y < 52.0:
		tag.position.y = at.y + half + 8.0
	c.draw_style_box(UIKit.box(UIKit.TEAL if known else UIKit.CORAL, 12), tag)
	c.draw_string(UIKit.FONT, tag.position + Vector2(0, 21), words, HORIZONTAL_ALIGNMENT_CENTER, wide, 19, UIKit.TEXT)


## What Khem has just photographed, as a card over the lower half of the screen.
func _build_result_card() -> void:
	_card = UIKit.panel(UIKit.box(UIKit.GLASS, 24, UIKit.LINE, 3, 18))
	_vp.add_child(_card)
	_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_left = 16
	_card.offset_right = -16
	_card.offset_bottom = -80
	_card.visible = false


func _fill_result_card(result: Dictionary) -> void:
	for old in _card.get_children():
		old.queue_free()
	var column := UIKit.column(6)
	_card.add_child(column)
	if not result.has("id"):
		column.add_child(UIKit.label("Nothing in the frame. Get closer, or zoom in.", 24, UIKit.TEXT, true))
		return
	var head := UIKit.row(10)
	head.add_child(UIKit.label(result["name"], 32, UIKit.TEXT, true))
	if result["new"]:
		var tag := UIKit.panel(UIKit.box(UIKit.GOLD, 14, UIKit.GOLD, 0, 5))
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag.add_child(UIKit.label(" New ", 21, UIKit.GOLD_INK))
		head.add_child(tag)
	column.add_child(head)
	if result.get("latin", "") != "":
		column.add_child(UIKit.label(result["latin"], 20, UIKit.TEAL_LIGHT))
	column.add_child(UIKit.label(result["fact"], 21, UIKit.TEXT_SOFT, true))
	if int(result["bonus"]) > 0:
		column.add_child(UIKit.label("+%d research data" % result["bonus"], 20, UIKit.TEAL_LIGHT))


# ---- Screen tap plumbing (finger taps land on the 3D screen) ----------------

## Convert a point in PHONE-LOCAL space (already inverse-transformed by the
## caller) to screen pixels. Returns (-1,-1) if it missed the glass.
func screen_to_pixel(local: Vector3) -> Vector2:
	if absf(local.x) > SCREEN_W * 0.5 or absf(local.y) > SCREEN_H * 0.5:
		return Vector2(-1, -1)
	return Vector2(
		(local.x + SCREEN_W * 0.5) / SCREEN_W * VP_W,
		(SCREEN_H * 0.5 - local.y) / SCREEN_H * VP_H)


## Forward a tap into the screen's own UI (buttons on the phone really work).
func push_screen_input(px: Vector2, pressed: bool) -> void:
	if _vp == null:
		return
	var mm := InputEventMouseMotion.new()
	mm.position = px
	_vp.push_input(mm)
	var mb := InputEventMouseButton.new()
	mb.position = px
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = pressed
	_vp.push_input(mb)
	if pressed:
		_ripples.items.append([px, 0.0])


func push_screen_scroll(px: Vector2, wheel: MouseButton) -> void:
	for pressed in [true, false]:
		var turn := InputEventMouseButton.new()
		turn.position = px
		turn.button_index = wheel
		turn.pressed = pressed
		_vp.push_input(turn)


func push_screen_hover(px: Vector2, held: bool) -> void:
	var glide := InputEventMouseMotion.new()
	glide.position = px
	glide.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	_vp.push_input(glide)
