extends Node3D

## Nong's beach bar, upgraded into a vibrant Pattaya-style neon nightclub:
## a glowing dance floor, pumping party music, energetic dancers and a bar where
## Khem can buy a cold beer, a cocktail or water. Built in world space — Khem
## just walks onto the floor. All child positions are LOCAL to this node.

const DANCER := "res://assets/characters/club_dancer_f/club_dancer_f.glb"
const DANCER_ANIM := "res://assets/characters/club_dancer_f/club_dancer_f_animations.tres"

var _lights: Array = []
var _t: float = 0.0


func _ready() -> void:
	# A REAL club building: four walls, roof and a swinging front door — the
	# dance floor, bar and dancers all live INSIDE. (The old version was an
	# open-air platform with the party spilling onto the street.)
	VenueUtils.shell(self, Vector3(15, 5.0, 12), Color(0.16, 0.12, 0.22), Color(1.0, 0.2, 0.7), 2.6)
	# Glowing dance floor
	VenueUtils.platform(self, Vector3(0, 0.02, 0), Vector2(12, 9), Color(0.12, 0.05, 0.2), 0.6)
	# Neon signage above the door outside + speakers inside
	VenueUtils.place(self, "res://assets/props/decorations/neon_sign.glb", Vector3(0, 5.4, 6.2), 180.0, 1.6, false)
	VenueUtils.glow_panel(self, Vector3(0, 3.4, 6.4), Vector2(9, 0.4), Color(0.9, 0.2, 0.8), 5.0)
	VenueUtils.place(self, "res://assets/props/decorations/dj_speaker.glb", Vector3(-5.2, 0, -3.5), 20.0, 2.2, true)
	VenueUtils.place(self, "res://assets/props/decorations/dj_speaker.glb", Vector3(5.2, 0, -3.5), -20.0, 2.2, true)
	# Back-wall neon glow strips (interior)
	VenueUtils.glow_panel(self, Vector3(0, 2.4, -5.7), Vector2(11, 0.4), Color(0.9, 0.2, 0.8), 5.0)
	VenueUtils.glow_panel(self, Vector3(0, 1.4, -5.7), Vector2(11, 0.25), Color(0.2, 0.7, 1.0), 5.0)

	# Coloured club lights (animated)
	var cols := [Color(1, 0.2, 0.7), Color(0.3, 0.5, 1.0), Color(0.4, 1.0, 0.6), Color(1.0, 0.6, 0.1)]
	var spots := [Vector3(-4, 4.5, -2), Vector3(4, 4.5, -2), Vector3(-4, 4.5, 3), Vector3(4, 4.5, 3)]
	for i in spots.size():
		_lights.append(VenueUtils.neon(self, spots[i], cols[i], 3.5, 11.0))

	# Dancers on the floor — same model, four different outfit tints.
	var dpos := [Vector3(-3, 0, 1), Vector3(3, 0, 1.5), Vector3(-1.5, 0, 3.5), Vector3(2, 0, -1)]
	var dtints := [Color(1.0, 0.7, 0.8), Color(0.7, 0.9, 1.0), Color(0.95, 0.95, 0.6), Color(0.8, 0.7, 1.0)]
	for i in dpos.size():
		_dancer(dpos[i], 180.0 + float(i) * 35.0, dtints[i])

	# Interior dressing: corner lounge, stocked bar, wall art, disco ball.
	var sofa1 := VenueUtils.place(self, "res://assets/props/furniture/club_sofa.glb", Vector3(-5.6, 0, 3.4), -90.0, 1.0, true)
	if sofa1:
		ModelUtils.center_model_xz(sofa1)
	var sofa2 := VenueUtils.place(self, "res://assets/props/furniture/club_sofa.glb", Vector3(-2.6, 0, 4.6), 25.0, 1.0, true)
	if sofa2:
		ModelUtils.center_model_xz(sofa2)
	VenueUtils.place(self, "res://assets/props/furniture/club_table.glb", Vector3(-4.0, 0, 3.6), 0.0, 0.9, true)
	VenueUtils.place(self, "res://assets/props/containers/beer_bottles_crate.glb", Vector3(6.6, 0, 5.0), 10.0, 0.8, true)
	var strip_cols := [Color(1.0, 0.5, 0.2), Color(0.9, 0.2, 0.8), Color(0.3, 0.8, 1.0)]
	for i in 3:
		var sl := VenueUtils.glow_panel(self, Vector3(-7.22, 1.6 + float(i) * 0.7, -0.5), Vector2(5.4, 0.12), strip_cols[i], 4.0)
		sl.rotation_degrees.y = 90
		var sr := VenueUtils.glow_panel(self, Vector3(7.22, 1.6 + float(i) * 0.7, -0.5), Vector2(5.4, 0.12), strip_cols[2 - i], 4.0)
		sr.rotation_degrees.y = -90
	var ball := MeshInstance3D.new()
	var bsm := SphereMesh.new()
	bsm.radius = 0.32
	bsm.height = 0.64
	ball.mesh = bsm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.85, 0.88, 0.95)
	bmat.metallic = 1.0
	bmat.roughness = 0.12
	ball.material_override = bmat
	add_child(ball)
	ball.position = Vector3(0, 4.1, 0)

	# Bar counter — buy drinks
	var counter := Node3D.new()
	counter.set_script(load("res://scripts/venues/shop_counter.gd"))
	counter.position = Vector3(5.5, 0, 4)
	counter.title = "Nong's Neon Bar"
	counter.prompt = "Buy a drink"
	counter.items = [
		{"id": "beer", "label": "Cold Beer", "price": 8, "icon": "res://assets/sprites/items/icon_beer.png", "kind": "consumable"},
		{"id": "cocktail", "label": "Tropical Cocktail", "price": 12, "icon": "res://assets/sprites/items/icon_cocktail.png", "kind": "consumable"},
		{"id": "water", "label": "Bottled Water", "price": 4, "icon": "res://assets/sprites/items/icon_water.png", "kind": "consumable"},
	]
	add_child(counter)
	VenueUtils.place(self, "res://assets/props/containers/beer_bottles_crate.glb", Vector3(6.4, 0, 5.2), 0.0, 0.8, true)

	# Music zone
	var zone := Area3D.new()
	zone.set_script(load("res://scripts/venues/music_zone.gd"))
	zone.music_path = GameManager.MUSIC_CLUB
	zone.ambient_path = GameManager.AMB_CLUB
	zone.box_size = Vector3(16, 6, 14)
	add_child(zone)


func _dancer(pos: Vector3, yaw: float, tint: Color = Color.WHITE) -> void:
	var d := Node3D.new()
	d.set_script(load("res://scripts/venues/ambient_dancer.gd"))
	d.model_path = DANCER
	d.anims_path = DANCER_ANIM
	d.clip = "ual1_Dance"
	d.face_yaw_deg = yaw
	d.tint = tint
	add_child(d)
	d.position = pos


func _process(delta: float) -> void:
	_t += delta
	for i in _lights.size():
		var l := _lights[i] as OmniLight3D
		if l:
			l.light_energy = 2.2 + 2.0 * absf(sin(_t * 2.6 + float(i) * 1.6))
