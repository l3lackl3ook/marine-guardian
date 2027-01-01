@tool
extends Node3D

## The Banhad Club — a brand-new neon-lit VIP entertainment venue.
## • Vibrant neon exterior with hostess greeters out front.
## • A seamless open-air VIP lounge: luxury sofas around a table, a karaoke stage.
## • An interactive karaoke machine (press E to sing + lights + music).
## • Invite greeters to your table — they walk in and settle on the sofas.
## All child positions are LOCAL to this node.

const DANCER := "res://assets/characters/club_dancer_f/club_dancer_f.glb"
const DANCER_ANIM := "res://assets/characters/club_dancer_f/club_dancer_f_animations.tres"

var _lights: Array = []
var _t: float = 0.0
var _table_pos: Vector3 = Vector3(0, 0, 2)
var _seats: Array = []

var _built_for_editor: bool = false


func _ready() -> void:
	# Run in both editor preview and runtime
	_build_interior()


func _build_interior() -> void:
	if Engine.is_editor_hint():
		# Clear existing children if rebuilding in editor
		for child in get_children():
			if child.get_script() != null and child.get_script().resource_path.contains("club_companion.gd"):
				continue
			remove_child(child)
			child.queue_free()
		_built_for_editor = true
	
	# A REAL VIP club building — the lounge, stage and karaoke all sit INSIDE
	# four walls with a swinging front door; hostesses greet outside it.
	VenueUtils.shell(self, Vector3(16, 4.8, 14), Color(0.14, 0.08, 0.18), Color(1.0, 0.1, 0.6), 2.6)
	# Sign + welcome neon above the door, outside.
	VenueUtils.place(self, "res://assets/props/decorations/neon_sign.glb", Vector3(0, 5.2, 7.2), 180.0, 1.8, false)
	VenueUtils.glow_panel(self, Vector3(0, 3.2, 7.4), Vector2(10, 0.5), Color(1.0, 0.1, 0.6), 5.5)
	# Interior back-wall glow strips.
	VenueUtils.glow_panel(self, Vector3(0, 3.0, -6.7), Vector2(12, 0.5), Color(1.0, 0.1, 0.6), 5.5)
	VenueUtils.glow_panel(self, Vector3(0, 1.6, -6.7), Vector2(12, 0.3), Color(0.5, 0.2, 1.0), 5.5)

	# VIP lounge deck (plush, softly glowing)
	VenueUtils.platform(self, Vector3(0, 0.02, 1.5), Vector2(14, 11), Color(0.16, 0.06, 0.22), 0.5)

	# VIP table + sofas in a U around it
	VenueUtils.place(self, "res://assets/props/furniture/club_table.glb", _table_pos, 0.0, 0.95, true)
	# Sofa model front is -Z (measured) — these yaws turn every seat to FACE
	# the VIP table. NOTE: no sofa in front of the door (z 5.5+) — the entrance
	# corridor stays clear so walking in never means squeezing past furniture.
	var sofas := [
		[Vector3(-4.6, 0, 2), -90.0], [Vector3(4.6, 0, 2), 90.0],
		[Vector3(-3.0, 0, 5), -40.0], [Vector3(3.0, 0, 5), 40.0],
	]
	_seats.clear()
	for s in sofas:
		var sofa := VenueUtils.place(self, "res://assets/props/furniture/club_sofa.glb", s[0], s[1], 1.0, true)
		if sofa:
			ModelUtils.center_model_xz(sofa)
			var yaw := deg_to_rad(s[1])
			var cushion: Vector3 = s[0] + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.08)
			cushion.y = ModelUtils.seat_height(sofa)
			_seats.append([cushion, yaw])

	# Interior dressing — the room should read as a lively VIP club, not a box:
	# red carpet runner from the door, disco ball over the stage, stocked bar,
	# wall art and greenery beside the entrance.
	VenueUtils.platform(self, Vector3(0, 0.03, 5.2), Vector2(2.0, 3.4), Color(0.55, 0.08, 0.12), 0.4)
	_disco_ball(Vector3(0, 3.9, -2.6))
	VenueUtils.place(self, "res://assets/props/containers/beer_bottles_crate.glb", Vector3(6.9, 0, 2.2), 15.0, 0.8, true)
	VenueUtils.place(self, "res://assets/props/containers/beer_bottles_crate.glb", Vector3(7.1, 0, 3.6), -20.0, 0.8, true)
	# Triple neon strips on each side wall (a flat glowing rectangle read as a
	# rendering bug, not decor).
	var strip_cols := [Color(1.0, 0.2, 0.6), Color(0.5, 0.3, 1.0), Color(0.2, 0.7, 1.0)]
	for i in 3:
		var sl := VenueUtils.glow_panel(self, Vector3(-7.72, 1.6 + float(i) * 0.7, 0.0), Vector2(6.0, 0.12), strip_cols[i], 4.0)
		sl.rotation_degrees.y = 90
		var sr := VenueUtils.glow_panel(self, Vector3(7.72, 1.6 + float(i) * 0.7, 0.0), Vector2(6.0, 0.12), strip_cols[2 - i], 4.0)
		sr.rotation_degrees.y = -90
	VenueUtils.place(self, "res://assets/environment/vegetation/bush_tropical.glb", Vector3(-5.8, 0, 6.0), 30.0, 1.1, false)
	VenueUtils.place(self, "res://assets/environment/vegetation/bush_tropical.glb", Vector3(5.8, 0, 6.0), -50.0, 1.1, false)

	# Karaoke stage against the back wall: raised deck, the machine's SCREEN
	# faces the sofas (rot 180 — it used to face the wall), speakers flank the
	# stage angled into the room.
	VenueUtils.platform(self, Vector3(0, 0.14, -4.8), Vector2(7.5, 3.4), Color(0.1, 0.02, 0.16), 0.8)
	var kar_tv := VenueUtils.place(self, "res://assets/props/decorations/karaoke_machine.glb", Vector3(0, 0.14, -5.2), 180.0, 1.6, true)
	if kar_tv:
		ModelUtils.center_model_xz(kar_tv)
	var spk_l := VenueUtils.place(self, "res://assets/props/decorations/dj_speaker.glb", Vector3(-5.2, 0, -5.4), 18.0, 2.0, true)
	if spk_l:
		ModelUtils.center_model_xz(spk_l)
	var spk_r := VenueUtils.place(self, "res://assets/props/decorations/dj_speaker.glb", Vector3(5.2, 0, -5.4), -18.0, 2.0, true)
	if spk_r:
		ModelUtils.center_model_xz(spk_r)

	# Stage lights (handed to the karaoke machine so they pulse while singing)
	var stage_cols := [Color(1, 0.2, 0.6), Color(0.3, 0.6, 1.0), Color(0.5, 1.0, 0.5)]
	var stage_lights: Array = []
	var lpos := [Vector3(-2.5, 3.6, -4.6), Vector3(0, 4.0, -4.6), Vector3(2.5, 3.6, -4.6)]
	for i in lpos.size():
		# Stage lights are pulsed by the karaoke machine, not the ambient loop.
		var sl := VenueUtils.neon(self, lpos[i], stage_cols[i], 2.6, 10.0)
		stage_lights.append(sl)

	var karaoke := Node3D.new()
	karaoke.set_script(load("res://scripts/venues/karaoke_machine.gd"))
	karaoke.position = Vector3(0, 0, -3.0)   # right at the stage front edge
	karaoke.lights = stage_lights
	add_child(karaoke)

	# Perimeter ambient neon
	for sp in [Vector3(-6, 4.2, 1), Vector3(6, 4.2, 1), Vector3(-6, 4.2, 6), Vector3(6, 4.2, 6)]:
		_lights.append(VenueUtils.neon(self, sp, Color(0.8, 0.3, 1.0), 2.4, 12.0))

	# A VIP bar counter (drinks) — with an actual visible bar: counter block,
	# glossy top and a stocked wall shelf (the old counter was an invisible
	# trigger floating in empty space).
	VenueUtils._solid(self, Vector3(6.0, 0.5, 3.0), Vector3(2.4, 1.0, 1.0), Color(0.24, 0.14, 0.3), true)
	VenueUtils._solid(self, Vector3(6.0, 1.04, 3.0), Vector3(2.7, 0.08, 1.2), Color(0.9, 0.75, 0.4), false)
	VenueUtils._solid(self, Vector3(7.55, 1.5, 3.0), Vector3(0.24, 0.06, 2.6), Color(0.35, 0.22, 0.42), false)
	VenueUtils._solid(self, Vector3(7.55, 2.2, 3.0), Vector3(0.24, 0.06, 2.6), Color(0.35, 0.22, 0.42), false)
	VenueUtils.place(self, "res://assets/props/containers/beer_bottles_crate.glb", Vector3(7.5, 1.53, 2.4), 0.0, 0.55, false)
	VenueUtils.place(self, "res://assets/props/containers/beer_bottles_crate.glb", Vector3(7.5, 2.23, 3.5), 0.0, 0.55, false)
	var counter := Node3D.new()
	counter.set_script(load("res://scripts/venues/shop_counter.gd"))
	counter.position = Vector3(6, 0, 3)
	counter.title = "Banhad VIP Bar"
	counter.prompt = "Buy a drink"
	counter.items = [
		{"id": "cocktail", "label": "Tropical Cocktail", "price": 12, "icon": "res://assets/sprites/items/icon_cocktail.png", "kind": "consumable"},
		{"id": "beer", "label": "Cold Beer", "price": 8, "icon": "res://assets/sprites/items/icon_beer.png", "kind": "consumable"},
		{"id": "water", "label": "Bottled Water", "price": 4, "icon": "res://assets/sprites/items/icon_water.png", "kind": "consumable"},
	]
	add_child(counter)

	# Hostess greeters out front, each tied to a free seat
	var greet_pos := [Vector3(-3, 0, 8.5), Vector3(0, 0, 9.0), Vector3(3, 0, 8.5)]
	var names := ["Ploy", "Fern", "Bow"]
	# Same base model, three visibly different outfits.
	var tints := [Color(1.0, 0.72, 0.78), Color(0.72, 0.85, 1.0), Color(0.85, 1.0, 0.75)]
	for i in greet_pos.size():
		var g := Node3D.new()
		g.set_script(load("res://scripts/venues/club_greeter.gd"))
		g.position = greet_pos[i]
		g.display_name = names[i]
		g.face_yaw_deg = 0.0
		g.model_path = DANCER
		g.anims_path = DANCER_ANIM
		g.tint = tints[i]
		g.seat_index = i
		g.club = self
		add_child(g)

	# Music zone
	var zone := Area3D.new()
	zone.set_script(load("res://scripts/venues/music_zone.gd"))
	zone.music_path = GameManager.MUSIC_CLUB
	zone.ambient_path = GameManager.AMB_CLUB
	zone.box_size = Vector3(16, 6, 18)
	add_child(zone)


## The greeter hands over to a guest who walks in and takes the given sofa.
func spawn_companion(greeter: Node3D, seat_index: int) -> void:
	var guest := Node3D.new()
	guest.set_script(load("res://scripts/venues/club_companion.gd"))
	guest.model_path = greeter.model_path
	guest.anims_path = greeter.anims_path
	guest.tint = greeter.tint
	guest.seat = _seats[seat_index][0]
	guest.seat_yaw = _seats[seat_index][1]
	guest.way_in = [Vector3(0, 0, 8.0), Vector3(0, 0, 5.4), Vector3(guest.seat.x * 0.45, 0, 3.6)] as Array[Vector3]
	guest.transform = greeter.transform
	add_child(guest)


func _disco_ball(pos: Vector3) -> void:
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	ball.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.88, 0.95)
	mat.metallic = 1.0
	mat.roughness = 0.12
	ball.material_override = mat
	add_child(ball)
	ball.position = pos
	var rod := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = 0.03
	cm.height = 0.7
	rod.mesh = cm
	rod.material_override = mat
	add_child(rod)
	rod.position = pos + Vector3(0, 0.6, 0)


func _process(delta: float) -> void:
	_t += delta
	for i in _lights.size():
		var l := _lights[i] as OmniLight3D
		if l:
			l.light_energy = 2.0 + 1.6 * absf(sin(_t * 2.2 + float(i) * 1.1))
