extends CanvasLayer

## Global overlay menus, redesigned as a cozy Thai field-journal suite:
##   Esc — Pause menu          I — Inventory (gear grid + detail page)
##   M   — Phone               C — Field Journal (Alba-style collector's book)
## Every panel shares the same warm paper / teal / marigold palette so the
## whole game reads like Khem's sun-bleached research notebook.
##
## Public API (used by other scripts — keep stable):
##   open_shop(title, items) · open_guitar(player) · close_guitar()
##   is_blocking() -> bool

const FONT_PATH := "res://assets/fonts/fredoka_text.tres"
const MINIMAP_SCRIPT := "res://scripts/minimap.gd"

# --- Cozy Thai palette ------------------------------------------------------
# Cool frosted sea-glass surfaces (replacing the old warm "web cream") — the
# whole menu suite now reads premium and on-brand instead of yellowish.
const PAPER := UIKit.GLASS
const PAPER_DARK := Color(0.03, 0.075, 0.095)
const PAPER_LINE := UIKit.LINE
const INK := UIKit.TEXT
const INK_SOFT := UIKit.TEXT_SOFT
const TEAL := UIKit.TEAL
const TEAL_LIGHT := UIKit.TEAL_LIGHT
const CORAL := UIKit.CORAL
const GOLD := UIKit.GOLD
const GREEN := Color(0.35, 0.80, 0.55)


var _font: Font
var root: Control
var dim: ColorRect
var pause_panel: Control
var settings_panel: Control
var inventory_panel: Control
var shop_panel: Control
var collection_panel: Control

var _inv_grid: GridContainer
var _inv_detail: VBoxContainer
var _inv_sel: String = ""          # "gear:id" or "food:id"

var _album_list: VBoxContainer
var _album_detail: VBoxContainer
var _album_progress: Label
var _album_footer: Label
var _album_sel: String = ""
var _album_pivots: Array = []

var _shop_title: Label
var _shop_data: Label
var _shop_list: VBoxContainer
var _shop_items: Array = []

var guitar_panel: Control
var _guitar_open: bool = false
var _guitar_player: Node = null

var _open: String = ""


## Spiral binding rings for the field journal.
class SpiralCol:
	extends Control

	func _draw() -> void:
		var n := int(maxf(size.y - 30.0, 0.0) / 40.0)
		for i in n:
			var y := 28.0 + i * 40.0
			draw_rect(Rect2(size.x * 0.5 - 3.0, y - 14.0, 6.0, 12.0), Color(0.30, 0.28, 0.25))
			draw_arc(Vector2(size.x * 0.5, y), 10.0, -0.4, PI + 0.4, 20, Color(0.62, 0.58, 0.52), 4.0)


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH)
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	dim = ColorRect.new()
	dim.color = Color(0.024, 0.11, 0.157, 0.62)   # deep abyss-teal scrim (premium)
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.visible = false

	_build_pause()
	_build_settings()
	_build_inventory()
	_build_collection()
	_build_shop()
	_build_guitar()


# ---- Style helpers ---------------------------------------------------------

func _mklabel(text: String, sz: int, col: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	if _font:
		l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _paper_sb(col: Color = PAPER, radius: int = 18, border_col: Color = PAPER_LINE, border: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border)
	sb.border_color = border_col
	return sb


## kind: "primary" (teal), "accent" (marigold), "soft" (paper), "danger" (coral)
func _mkbutton(text: String, kind: String = "primary", min_size: Vector2 = Vector2(320, 54)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	if _font:
		b.add_theme_font_override("font", _font)
		b.add_theme_font_size_override("font_size", 22)
	var bg: Color
	var fg: Color
	match kind:
		"accent":
			bg = GOLD
			fg = Color(0.30, 0.21, 0.04)
		"soft":
			bg = UIKit.RAISED
			fg = INK
		"danger":
			bg = CORAL
			fg = Color(0.12, 0.04, 0.02)
		_:
			bg = TEAL
			fg = Color(0.96, 0.99, 0.97)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(int(min_size.y * 0.5))   # full pill
	sb.shadow_color = Color(0.02, 0.12, 0.16, 0.35)   # tactile drop "shelf"
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	b.add_theme_stylebox_override("normal", sb)
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = bg.lightened(0.10)
	b.add_theme_stylebox_override("hover", hov)
	var prs := sb.duplicate() as StyleBoxFlat
	prs.bg_color = bg.darkened(0.10)
	b.add_theme_stylebox_override("pressed", prs)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, fg)
	return b


## A centered paper card with a decorated title. Returns [wrapper, vbox].
func _make_card(title: String, width: float) -> Array:
	var cc := CenterContainer.new()
	root.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.visible = false
	# Premium "deep-sea glass" card — a cool frosted panel with a teal frame and
	# a soft ocean glow (no warm web-cream), larger and rounder for a luxury feel.
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.10, 0.13, 0.95)      # obsidian frosted glass
	sb.set_corner_radius_all(30)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.20, 0.65, 0.58, 0.85)  # glowing teal frame
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)     # deep drop shadow
	sb.shadow_size = 36
	sb.shadow_offset = Vector2(0, 16)
	panel.add_theme_stylebox_override("panel", sb)
	cc.add_child(panel)
	var m := MarginContainer.new()
	for s in ["margin_left", "margin_right"]:
		m.add_theme_constant_override(s, 46)
	for s in ["margin_top", "margin_bottom"]:
		m.add_theme_constant_override(s, 36)
	panel.add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	vb.custom_minimum_size = Vector2(width, 0)
	m.add_child(vb)
	var t := _mklabel(title, 36, Color(0.85, 0.95, 0.92))    # bright ocean heading
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	# Gold/coral accent underline.
	var underline := HBoxContainer.new()
	underline.alignment = BoxContainer.ALIGNMENT_CENTER
	underline.add_theme_constant_override("separation", 6)
	vb.add_child(underline)
	for i in 3:
		var strip := ColorRect.new()
		strip.color = [Color("#f2c14e"), Color("#ee7f63"), Color("#f2c14e")][i]
		strip.custom_minimum_size = Vector2([52, 24, 52][i], 4)
		underline.add_child(strip)
	return [cc, vb]


func _chip(text: String, col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(11)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	p.add_theme_stylebox_override("panel", sb)
	var l := _mklabel(text, 17, Color(1, 1, 1, 0.97))
	p.add_child(l)
	return p


func _mkicon(path: String, sz: float = 52.0) -> TextureRect:
	var icon := TextureRect.new()
	if path != "" and ResourceLoader.exists(path):
		icon.texture = load(path)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(sz, sz)
	return icon


func _mkrow() -> Array:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _paper_sb(PAPER_DARK, 14))
	var m := MarginContainer.new()
	for s in ["margin_left", "margin_right"]:
		m.add_theme_constant_override(s, 14)
	for s in ["margin_top", "margin_bottom"]:
		m.add_theme_constant_override(s, 8)
	row.add_child(m)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	m.add_child(hb)
	return [row, hb]


# ---- Pause -----------------------------------------------------------------

func _build_pause() -> void:
	var made := _make_card("Taking a Breather", 360)
	pause_panel = made[0]
	var vb := made[1] as VBoxContainer
	var resume := _mkbutton("Back to the Bay", "primary")
	resume.pressed.connect(func(): _close_all())
	vb.add_child(resume)
	var album := _mkbutton("Field Journal   [C]", "accent")
	album.pressed.connect(func(): _switch("collection"))
	vb.add_child(album)
	var inv := _mkbutton("Inventory   [I]", "soft")
	inv.pressed.connect(func(): _switch("inventory"))
	vb.add_child(inv)
	var phone := _mkbutton("Phone   [M]", "soft")
	phone.pressed.connect(func():
		# The phone is a real 3D device now — Khem pulls it up in-world.
		_close_all()
		var p := get_tree().get_first_node_in_group("player")
		if p and p.has_method("toggle_phone_map"):
			p.toggle_phone_map())
	vb.add_child(phone)
	var settings := _mkbutton("Settings", "soft")
	settings.pressed.connect(func(): _switch("settings"))
	vb.add_child(settings)
	var menu := _mkbutton("Main Menu", "danger")
	menu.pressed.connect(_to_main_menu)
	vb.add_child(menu)


func _build_settings() -> void:
	var made := _make_card("Settings", 560)
	settings_panel = made[0]
	var vb := made[1] as VBoxContainer
	vb.add_child(SettingsForm.new())
	var back := _mkbutton("Back", "soft")
	back.pressed.connect(func(): _switch("pause"))
	vb.add_child(back)


# ---- Inventory (gear grid + detail page) ------------------------------------

func _build_inventory() -> void:
	var made := _make_card("Khem's Pack", 720)
	inventory_panel = made[0]
	var vb := made[1] as VBoxContainer
	var sub := _mklabel("Gear on the left — tap anything to inspect it.", 18, INK_SOFT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 20)
	vb.add_child(hb)

	_inv_grid = GridContainer.new()
	_inv_grid.columns = 4
	_inv_grid.add_theme_constant_override("h_separation", 10)
	_inv_grid.add_theme_constant_override("v_separation", 10)
	hb.add_child(_inv_grid)

	var detail_panel := PanelContainer.new()
	detail_panel.add_theme_stylebox_override("panel", _paper_sb(PAPER_DARK, 16))
	detail_panel.custom_minimum_size = Vector2(330, 300)
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(detail_panel)
	var dm := MarginContainer.new()
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		dm.add_theme_constant_override(s, 16)
	detail_panel.add_child(dm)
	_inv_detail = VBoxContainer.new()
	_inv_detail.add_theme_constant_override("separation", 10)
	dm.add_child(_inv_detail)

	var close := _mkbutton("Close", "soft")
	close.pressed.connect(func(): _close_all())
	vb.add_child(close)
	GameManager.inventory_changed.connect(_refresh_inventory)


const ICON_PNG := {
	"underwater_camera": "res://assets/ui/icons/icon_camera.png",
	"oxygen_tank": "res://assets/ui/icons/icon_oxygen.png",
	"research_log": "res://assets/ui/icons/icon_quest.png",
	"guitar": "res://assets/ui/icons/icon_guitar.png",
	"water": "res://assets/ui/icons/icon_water.png",
	"mango": "res://assets/ui/icons/icon_mango.png",
	"beer": "res://assets/ui/icons/icon_beer.png",
	"cocktail": "res://assets/ui/icons/icon_cocktail.png",
	"noodles": "res://assets/ui/icons/icon_noodles.png",
}


func _inv_slot(icon_path: String, sel_key: String, equipped: bool, count: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(76, 76)
	b.focus_mode = Control.FOCUS_NONE
	var selected := _inv_sel == sel_key
	# Circular polished-pebble tile (design-system ItemSlot): pale pebble fill,
	# gold ring when selected, seafoam glow ring when equipped.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.28, 0.30) if selected else Color(0.08, 0.15, 0.18)
	sb.set_corner_radius_all(38)
	sb.set_border_width_all(3 if (selected or equipped) else 2)
	sb.border_color = GOLD if selected else (Color(0.3, 0.8, 0.7) if equipped else Color(0.2, 0.35, 0.35))
	sb.shadow_color = Color(0.2, 0.8, 0.7, 0.4) if equipped else Color(0.0, 0.0, 0.0, 0.4)
	sb.shadow_size = 9 if equipped else 5
	sb.shadow_offset = Vector2(0, 3)
	b.add_theme_stylebox_override("normal", sb)
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = Color(0.18, 0.32, 0.35)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# Icon: prefer the real design art, then any passed sprite, else the vector.
	var id := sel_key.get_slice(":", 1)
	var png: String = ICON_PNG.get(id, "")
	if png == "" and icon_path != "" and ResourceLoader.exists(icon_path):
		png = icon_path
	if png != "" and ResourceLoader.exists(png):
		var ic := _mkicon(png, 48.0)
		ic.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		ic.offset_left = -24
		ic.offset_top = -24
		ic.offset_right = 24
		ic.offset_bottom = 24
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
	else:
		var gi := GearIcon.new()
		gi.kind = _gear_icon_kind(sel_key)
		gi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gi.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		gi.offset_left = -26
		gi.offset_top = -26
		gi.offset_right = 26
		gi.offset_bottom = 26
		b.add_child(gi)
	if count > 1:
		var cl := _mklabel("×%d" % count, 18, INK)
		cl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		cl.offset_left = -30
		cl.offset_top = -22
		cl.offset_right = -6
		cl.offset_bottom = -4
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cl)
	if equipped:
		var mark := UIKit.glyph("check", 22, TEAL_LIGHT)
		b.add_child(mark)
		mark.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		mark.position += Vector2(-4, 4)
	b.pressed.connect(func():
		_inv_sel = sel_key
		AudioManager.play_sfx_path(GameManager.SFX_CLICK, -12.0)
		_refresh_inventory())
	return b


func _gear_icon_kind(sel_key: String) -> String:
	var id := sel_key.get_slice(":", 1)
	match id:
		"underwater_camera": return "camera"
		"oxygen_tank": return "tank"
		"dive_fins": return "fins"
		"research_log": return "journal"
		"guitar": return "guitar"
		"mango": return "mango"
		"water", "beer", "cocktail": return "bottle"
	return "pack"


func _refresh_inventory() -> void:
	if _inv_grid == null:
		return
	for c in _inv_grid.get_children():
		c.queue_free()
	# Default selection: first gear item.
	if _inv_sel == "" and not GameManager.inventory.is_empty():
		_inv_sel = "gear:" + String(GameManager.inventory[0].get("id", ""))
	for it in GameManager.inventory:
		var id := String(it.get("id", ""))
		_inv_grid.add_child(_inv_slot("", "gear:" + id,
			bool(it.get("equipped", false)), 0))
	for cns in GameManager.consumables:
		var cid := String(cns.get("id", ""))
		_inv_grid.add_child(_inv_slot(String(cns.get("icon", "")), "food:" + cid,
			false, int(cns.get("count", 0))))
	_refresh_inv_detail()


func _refresh_inv_detail() -> void:
	if _inv_detail == null:
		return
	for c in _inv_detail.get_children():
		c.queue_free()
	var parts := _inv_sel.split(":")
	if parts.size() != 2:
		return
	var kind := parts[0]
	var id := parts[1]
	if kind == "gear":
		var it := GameManager.get_item(id)
		if it.is_empty():
			return
		_inv_detail.add_child(_mklabel(String(it.get("name", "?")), 24, GOLD))
		if it.get("equipped", false):
			_inv_detail.add_child(_chip("Equipped", GREEN))
		var d := _mklabel(String(it.get("desc", "")), 17, INK_SOFT)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(280, 0)
		_inv_detail.add_child(d)
		if it.get("equipable", false):
			var spacer := Control.new()
			spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
			_inv_detail.add_child(spacer)
			var eq: bool = it.get("equipped", false)
			var btn := _mkbutton("Unequip" if eq else "Equip", "soft" if eq else "accent", Vector2(200, 48))
			btn.pressed.connect(func():
				GameManager.set_equipped(id, not GameManager.is_equipped(id))
				AudioManager.play_sfx_path(GameManager.SFX_CLICK, -8.0))
			_inv_detail.add_child(btn)
	else:
		var found := {}
		for cns in GameManager.consumables:
			if String(cns.get("id", "")) == id:
				found = cns
				break
		if found.is_empty():
			# Item was eaten — fall back to first gear item.
			_inv_sel = ""
			return
		_inv_detail.add_child(_mklabel(String(found.get("name", "?")), 24, GOLD))
		_inv_detail.add_child(_chip("×%d in pack" % int(found.get("count", 0)), TEAL_LIGHT))
		_inv_detail.add_child(_mklabel("Restores %d stamina." % int(found.get("restore", 0)), 17, INK_SOFT))
		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_inv_detail.add_child(spacer)
		var use_btn := _mkbutton("Drink it!" if found.get("drink", false) else "Eat it!", "accent", Vector2(200, 48))
		use_btn.pressed.connect(func(): _use_consumable(id))
		_inv_detail.add_child(use_btn)


func _use_consumable(item_id: String) -> void:
	AudioManager.play_sfx_path(GameManager.SFX_CLICK, -8.0)
	_close_all()
	var p := get_tree().get_first_node_in_group("player")
	if p and p.has_method("consume_item"):
		p.consume_item(item_id)


# ---- Field Journal (species collector's notebook) ---------------------------
## Alba-style: a spiral notebook. Left page lists every species in the volume
## (silhouetted until photographed); right page is the full collector entry
## with a live spinning 3D model, rarity, habitat, and field notes.

func _build_collection() -> void:
	collection_panel = CenterContainer.new()
	root.add_child(collection_panel)
	collection_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	collection_panel.visible = false

	var book := PanelContainer.new()
	var cover := _paper_sb(Color(0.36, 0.55, 0.50), 26, Color(0.26, 0.42, 0.38), 4)
	cover.shadow_color = Color(0, 0, 0, 0.4)
	cover.shadow_size = 24
	book.add_theme_stylebox_override("panel", cover)
	collection_panel.add_child(book)

	var bm := MarginContainer.new()
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		bm.add_theme_constant_override(s, 18)
	book.add_child(bm)

	var pages := HBoxContainer.new()
	pages.add_theme_constant_override("separation", 0)
	bm.add_child(pages)

	# LEFT PAGE — the index.
	var left := PanelContainer.new()
	left.add_theme_stylebox_override("panel", _paper_sb(PAPER, 14))
	left.custom_minimum_size = Vector2(400, 560)
	pages.add_child(left)
	var lm := MarginContainer.new()
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		lm.add_theme_constant_override(s, 20)
	left.add_child(lm)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	lm.add_child(lv)

	lv.add_child(_mklabel("FIELD JOURNAL", 18, INK_SOFT))
	var vol_title := _mklabel("Vol. %d — %s" % [GameManager.ALBUM_VOLUME.vol, GameManager.ALBUM_VOLUME.name], 28, TEAL_LIGHT)
	lv.add_child(vol_title)
	lv.add_child(_mklabel(String(GameManager.ALBUM_VOLUME.subtitle), 18, INK_SOFT))
	_album_progress = _mklabel("", 17, GOLD)
	lv.add_child(_album_progress)
	var sep := ColorRect.new()
	sep.color = PAPER_LINE
	sep.custom_minimum_size = Vector2(0, 2)
	lv.add_child(sep)
	_album_list = VBoxContainer.new()
	_album_list.add_theme_constant_override("separation", 6)
	_album_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(_album_list)
	_album_footer = _mklabel("", 18, INK_SOFT)
	_album_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lv.add_child(_album_footer)

	# SPIRAL SPINE.
	var spine := SpiralCol.new()
	spine.custom_minimum_size = Vector2(34, 0)
	pages.add_child(spine)

	# RIGHT PAGE — the collector entry.
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", _paper_sb(PAPER, 14))
	right.custom_minimum_size = Vector2(440, 560)
	pages.add_child(right)
	var rm := MarginContainer.new()
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		rm.add_theme_constant_override(s, 22)
	right.add_child(rm)
	_album_detail = VBoxContainer.new()
	_album_detail.add_theme_constant_override("separation", 10)
	rm.add_child(_album_detail)


func _album_entry_btn(sid: String, idx: int) -> Button:
	var data: Dictionary = GameManager.SPECIES[sid]
	var found := GameManager.is_discovered(sid)
	var selected := _album_sel == sid
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 52)
	b.focus_mode = Control.FOCUS_NONE
	var sb := _paper_sb(UIKit.RAISED.lightened(0.06) if selected else UIKit.RAISED, 12,
		GOLD if selected else PAPER_LINE, 3 if selected else 1)
	b.add_theme_stylebox_override("normal", sb)
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = UIKit.RAISED.lightened(0.12)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 10
	hb.offset_right = -10
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	var num := _mklabel("%02d" % (idx + 1), 17, GOLD if found else INK_SOFT)
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(num)
	var nm := _mklabel(String(data.get("name", sid)) if found else "? ? ? ? ?", 19,
		INK if found else INK_SOFT)
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(nm)
	var rar := ColorRect.new()
	rar.custom_minimum_size = Vector2(12, 12)
	rar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rar.color = GameManager.rarity_color(String(data.get("rarity", ""))) if found else UIKit.LINE
	hb.add_child(rar)
	hb.add_child(UIKit.glyph("check" if found else "photo", 22, TEAL_LIGHT if found else UIKit.LINE))

	b.pressed.connect(func():
		_album_sel = sid
		AudioManager.play_sfx_path(GameManager.SFX_CLICK, -12.0)
		_refresh_collection())
	return b


func _refresh_collection() -> void:
	if _album_list == null:
		return
	_album_pivots.clear()
	for c in _album_list.get_children():
		c.queue_free()
	for c in _album_detail.get_children():
		c.queue_free()
	if _album_sel == "" or not GameManager.SPECIES.has(_album_sel):
		_album_sel = GameManager.SPECIES.keys()[0]

	var idx := 0
	for sid in GameManager.SPECIES:
		_album_list.add_child(_album_entry_btn(sid, idx))
		idx += 1

	_album_progress.text = "Photographed  %d / %d" % [GameManager.discovered_count(), GameManager.total_species()]
	if GameManager.album_complete():
		_album_footer.text = "Volume 1 complete! Word is the research council is planning expeditions to new shores..."
		_album_footer.add_theme_color_override("font_color", GOLD)
	else:
		_album_footer.text = "Fill every page of Vol. 1 to earn your senior researcher badge — and whatever comes next."

	_refresh_album_detail()


func _refresh_album_detail() -> void:
	var sid := _album_sel
	var data: Dictionary = GameManager.SPECIES[sid]
	var found := GameManager.is_discovered(sid)

	if found:
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		_album_detail.add_child(top)
		var nm := _mklabel(String(data.get("name", sid)), 30, INK)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nm)
		var rarity := String(data.get("rarity", ""))
		var chip := _chip(rarity, GameManager.rarity_color(rarity))
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(chip)
		_album_detail.add_child(_mklabel("%s  ·  %s" % [data.get("thai", ""), data.get("latin", "")], 18, INK_SOFT))

		# Live spinning model on a sea-tone plate.
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", _paper_sb(Color(0.76, 0.89, 0.86), 14, Color(0.6, 0.78, 0.74), 2))
		_album_detail.add_child(frame)
		var svc := SubViewportContainer.new()
		svc.stretch = true
		svc.custom_minimum_size = Vector2(380, 220)
		frame.add_child(svc)
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		svc.add_child(vp)
		var pivot := Node3D.new()
		vp.add_child(pivot)
		var model_path := String(data.get("model", ""))
		if ResourceLoader.exists(model_path):
			var scene := load(model_path) as PackedScene
			if scene:
				var mdl := scene.instantiate() as Node3D
				pivot.add_child(mdl)
				ModelUtils.scale_to_height(mdl, 0.85)
				ModelUtils.ground_model(mdl, -0.42)
		var cam := Camera3D.new()
		cam.position = Vector3(0, 0.05, 1.65)
		cam.fov = 40.0
		vp.add_child(cam)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-35, 40, 0)
		sun.light_energy = 1.5
		vp.add_child(sun)
		_album_pivots.append(pivot)

		var hab := HBoxContainer.new()
		hab.add_theme_constant_override("separation", 8)
		_album_detail.add_child(hab)
		hab.add_child(UIKit.glyph("map", 24, TEAL_LIGHT))
		hab.add_child(_mklabel(String(data.get("habitat", "")), 17, TEAL_LIGHT))

		var fact := _mklabel(String(data.get("fact", "")), 18, INK_SOFT)
		fact.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fact.custom_minimum_size = Vector2(390, 0)
		_album_detail.add_child(fact)

		var stamp := _chip("Photographed", GREEN.darkened(0.35))
		stamp.rotation_degrees = -3.0
		_album_detail.add_child(stamp)
	else:
		_album_detail.add_child(_mklabel("? ? ?", 30, INK_SOFT))
		_album_detail.add_child(_mklabel("An unidentified resident of %s." % GameManager.ALBUM_VOLUME.name, 18, INK_SOFT))
		var mystery := PanelContainer.new()
		mystery.add_theme_stylebox_override("panel", _paper_sb(PAPER_DARK, 14))
		_album_detail.add_child(mystery)
		var q := _mklabel("?", 96, UIKit.LINE)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		q.custom_minimum_size = Vector2(380, 220)
		mystery.add_child(q)
		var hint := _mklabel("Likely habitat:  %s" % String(data.get("habitat", "unknown")), 17, TEAL_LIGHT)
		_album_detail.add_child(hint)
		var tip := _mklabel("Raise your phone (Right Click) and snap it to fill in this page.", 18, INK_SOFT)
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.custom_minimum_size = Vector2(390, 0)
		_album_detail.add_child(tip)


func _process(delta: float) -> void:
	if _open == "collection":
		for p in _album_pivots:
			if is_instance_valid(p):
				(p as Node3D).rotate_y(delta * 0.9)


# ---- Shop -------------------------------------------------------------
# (The phone — GPS map + contacts — is a real 3D device in Khem's hands now:
#  the M key routes to player.toggle_phone_map(), see _unhandled_input.)

func _build_shop() -> void:
	var made := _make_card("Shop", 560)
	shop_panel = made[0]
	var vb := made[1] as VBoxContainer
	_shop_title = vb.get_child(0) as Label
	_shop_data = _mklabel("", 19, GOLD)
	_shop_data.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_shop_data)
	_shop_list = VBoxContainer.new()
	_shop_list.add_theme_constant_override("separation", 10)
	vb.add_child(_shop_list)
	var close := _mkbutton("Done", "soft")
	close.pressed.connect(func(): _close_all())
	vb.add_child(close)


func open_shop(title: String, items: Array) -> void:
	_shop_items = items
	if _shop_title:
		_shop_title.text = title
	_refresh_shop()
	_switch("shop")


func _refresh_shop() -> void:
	if _shop_list == null:
		return
	for c in _shop_list.get_children():
		c.queue_free()
	if _shop_data:
		_shop_data.text = "Research data:  %d" % GameManager.research_data
	for item in _shop_items:
		var made := _mkrow()
		_shop_list.add_child(made[0])
		var hb := made[1] as HBoxContainer
		hb.add_child(_mkicon(str(item.get("icon", "")), 52.0))
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)
		info.add_child(_mklabel(str(item.get("label", "?")), 21))
		var price: int = int(item.get("price", 0))
		var kind: String = item.get("kind", "consumable")
		var owned: bool = kind == "guitar" and GameManager.has_gear(str(item.get("id", "")))
		if owned:
			var btn := _mkbutton("Owned", "soft", Vector2(150, 46))
			btn.disabled = true
			hb.add_child(btn)
		else:
			var btn := _mkbutton("Buy  %d" % price, "accent", Vector2(150, 46))
			var iid: String = item.get("id", "")
			btn.pressed.connect(func(): _buy(iid, price, kind))
			hb.add_child(btn)


func _buy(item_id: String, price: int, kind: String) -> void:
	if not GameManager.spend_data(price):
		AudioManager.play_sfx_path(GameManager.SFX_CLICK, -4.0)
		var p0 := get_tree().get_first_node_in_group("hud")
		if p0 and p0.has_method("show_toast"):
			p0.show_toast("Not enough research data — go photograph more reef life!", Color(1.0, 0.6, 0.4))
		return
	AudioManager.play_sfx_path(GameManager.SFX_CLICK, -8.0)
	if kind == "guitar":
		GameManager.add_gear("guitar", "Acoustic Guitar", "Equip it, then press E anywhere to busk and pick a tune.", true)
		var hud := get_tree().get_first_node_in_group("hud")
		if hud and hud.has_method("show_toast"):
			hud.show_toast("Bought a guitar!  Equip it from your inventory, then press E to play.", Color(1.0, 0.86, 0.5))
		_refresh_shop()
	else:
		GameManager.add_consumable(item_id, 1)
		_use_consumable(item_id)


# ---- Guitar busking picker (non-pausing) ---------------------------------

func _build_guitar() -> void:
	guitar_panel = Control.new()
	root.add_child(guitar_panel)
	guitar_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	guitar_panel.visible = false
	var cc := CenterContainer.new()
	guitar_panel.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	cc.offset_top = -150
	cc.offset_bottom = -24
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _paper_sb(PAPER, 18, Color(0.72, 0.62, 0.45), 3))
	cc.add_child(panel)
	var m := MarginContainer.new()
	for s in ["margin_left", "margin_right"]:
		m.add_theme_constant_override(s, 28)
	for s in ["margin_top", "margin_bottom"]:
		m.add_theme_constant_override(s, 16)
	panel.add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	m.add_child(vb)
	var t := _mklabel("Pick a tune to play", 22, TEAL_LIGHT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hb)
	for style in GameManager.GUITAR_TRACKS.keys():
		var sb := _mkbutton(style, "soft", Vector2(170, 50))
		var track: String = GameManager.GUITAR_TRACKS[style]
		sb.pressed.connect(func(): _play_guitar_track(track))
		hb.add_child(sb)
	var stop := _mkbutton("Put guitar away", "danger", Vector2(280, 46))
	stop.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stop.pressed.connect(func():
		if _guitar_player and _guitar_player.has_method("stop_performance"):
			_guitar_player.stop_performance()
		else:
			close_guitar())
	vb.add_child(stop)


func open_guitar(player: Node) -> void:
	_guitar_player = player
	_guitar_open = true
	guitar_panel.visible = true
	Pointer.release()


func _play_guitar_track(track: String) -> void:
	if ResourceLoader.exists(track):
		AudioManager.play_music_path(track, -5.0, 0.4)
	AudioManager.play_sfx_path(GameManager.SFX_GUITAR, -6.0)


func close_guitar() -> void:
	if not _guitar_open:
		return
	_guitar_open = false
	guitar_panel.visible = false
	_guitar_player = null
	AudioManager.play_music_path(GameManager.MUSIC_EXPLORE, -9.0, 1.0)
	if _in_gameplay():
		Pointer.hold()


func is_blocking() -> bool:
	return _open != "" or _guitar_open


# ---- Open / close state ---------------------------------------------------

func _in_gameplay() -> bool:
	return get_tree().get_first_node_in_group("hud") != null


func _switch(target: String) -> void:
	pause_panel.visible = false
	settings_panel.visible = false
	inventory_panel.visible = false
	shop_panel.visible = false
	collection_panel.visible = false
	_open = target
	match target:
		"collection":
			_refresh_collection()
			collection_panel.visible = true
		"pause":
			pause_panel.visible = true
		"settings":
			settings_panel.visible = true
		"inventory":
			_refresh_inventory()
			inventory_panel.visible = true
		"shop":
			_refresh_shop()
			shop_panel.visible = true
	dim.visible = true
	get_tree().paused = true
	Pointer.release()
	AudioManager.play_sfx_path(GameManager.SFX_CLICK, -10.0)


func _close_all() -> void:
	_open = ""
	dim.visible = false
	pause_panel.visible = false
	settings_panel.visible = false
	inventory_panel.visible = false
	shop_panel.visible = false
	collection_panel.visible = false
	get_tree().paused = false
	if _in_gameplay():
		# Keep the cursor free if Khem still has the map app up on his phone.
		var p := get_tree().get_first_node_in_group("player")
		if p and p._on_phone_page():
			Pointer.release()
		else:
			Pointer.hold()


func _to_main_menu() -> void:
	GameManager.save_game()
	_close_all()
	AudioManager.play_sfx_path(GameManager.SFX_CLICK, -6.0)
	GameManager.go_to_scene(GameManager.SCENE_MENU, 0.6)


func _unhandled_input(event: InputEvent) -> void:
	if not _in_gameplay():
		return
	if _guitar_open:
		if event.is_action_pressed("pause"):
			if _guitar_player and _guitar_player.has_method("stop_performance"):
				_guitar_player.stop_performance()
			else:
				close_guitar()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		if _open == "":
			_switch("pause")
		else:
			_close_all()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory"):
		if _open == "inventory":
			_close_all()
		else:
			_switch("inventory")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("phone"):
		# M = Khem physically pulls his phone up (3D map app), no 2D menu.
		if _open != "":
			_close_all()
		var p := get_tree().get_first_node_in_group("player")
		if p and p.has_method("toggle_phone_map"):
			p.toggle_phone_map()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C:
		if _open == "collection":
			_close_all()
		else:
			_switch("collection")
		get_viewport().set_input_as_handled()
