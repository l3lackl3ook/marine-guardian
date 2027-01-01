extends Node3D

## A music shop with buskers playing out front. Khem can buy an acoustic guitar
## here; once equipped he can press E anywhere to busk and pick a tune.
## Child positions are LOCAL to this node.

const MUSICIAN := "res://assets/characters/street_musician/street_musician.glb"
const MUSICIAN_ANIM := "res://assets/characters/street_musician/street_musician_animations.tres"


func _ready() -> void:
	VenueUtils.place(self, "res://assets/environment/buildings/music_shop.glb", Vector3(0, 0, -4), 0.0, 6.0, true)
	VenueUtils.glow_panel(self, Vector3(0, 3.2, -3.2), Vector2(6, 0.5), Color(1.0, 0.55, 0.2), 3.5)
	VenueUtils.neon(self, Vector3(0, 3.0, 0), Color(1.0, 0.7, 0.4), 2.2, 10.0)

	# A LIVING busker duo: the guitarist sits on his stool playing a real
	# acoustic set (positional audio, guitar on his lap), stands up for breaks;
	# his bandmate hangs out beside him.
	var m1 := Node3D.new()
	m1.set_script(load("res://scripts/venues/busker.gd"))
	m1.display_name = "Krit"
	m1.face_yaw_deg = 160.0
	m1.tint = Color(1.0, 0.82, 0.6)   # warm shirt — reads as a different busker
	m1.lines = PackedStringArray(["This corner has the best acoustics in town.",
		"Buy a guitar inside — I'll teach you a chord or two!"])
	add_child(m1)
	m1.position = Vector3(-3, 0, 2.5)

	var m2 := Node3D.new()
	m2.set_script(load("res://scripts/venues/ambient_dancer.gd"))
	m2.model_path = MUSICIAN
	m2.anims_path = MUSICIAN_ANIM
	m2.clip = "ual1_Idle_Talking"
	m2.face_yaw_deg = 200.0
	m2.height_m = 1.78
	m2.tint = Color(0.65, 0.8, 1.0)   # cool shirt
	add_child(m2)
	m2.position = Vector3(-1.2, 0, 3.2)

	# Shop counter — buy the guitar
	var counter := Node3D.new()
	counter.set_script(load("res://scripts/venues/shop_counter.gd"))
	counter.position = Vector3(0.5, 0, 1.5)
	counter.title = "Banhad Music Shop"
	counter.prompt = "Browse instruments"
	counter.items = [
		{"id": "guitar", "label": "Acoustic Guitar", "price": 40, "icon": "res://assets/sprites/items/icon_guitar.png", "kind": "guitar"},
	]
	add_child(counter)
