extends Node3D

## Lung Kit's luxurious island restaurant: a raised dining deck with a line cook
## at the pass, a waiter moving between tables, warm lantern lighting and a
## kitchen counter where Khem orders hot food to restore stamina.
## Child positions are LOCAL to this node. (Lung Kit himself is spawned by the
## hub at this location so his friendship/affinity wiring stays intact.)

const COOK := "res://assets/characters/restaurant_cook/restaurant_cook.glb"
const COOK_ANIM := "res://assets/characters/restaurant_cook/restaurant_cook_animations.tres"
const WAITER := "res://assets/characters/restaurant_waiter/restaurant_waiter.glb"
const WAITER_ANIM := "res://assets/characters/restaurant_waiter/restaurant_waiter_animations.tres"

const PORCH := 0.839


func _ready() -> void:
	# Dining deck floor decal
	VenueUtils.platform(self, Vector3(0, 0.025, 1), Vector2(16, 13), Color(0.42, 0.3, 0.2), 0.0)
	# Restaurant building
	VenueUtils.place(self, "res://assets/environment/buildings/island_restaurant.glb", Vector3(0, 0, -5), 180.0, 7.0, true)

	# Dining tables
	for tp in [Vector3(-4, 0, 2), Vector3(4, 0, 2), Vector3(0, 0, 5)]:
		VenueUtils.place(self, "res://assets/props/furniture/club_table.glb", tp, 0.0, 0.9, true)
	VenueUtils.place(self, "res://assets/props/containers/fruit_crate.glb", Vector3(-6, 0, -2), 15.0, 0.8, true)

	# Warm lantern lighting
	for lp in [Vector3(-4, 3, 1), Vector3(4, 3, 1), Vector3(0, 3.2, -3)]:
		VenueUtils.neon(self, lp, Color(1.0, 0.78, 0.45), 2.4, 10.0)
	VenueUtils.glow_panel(self, Vector3(0, 3.55, -2.7), Vector2(3.6, 0.16), Color(1.0, 0.7, 0.35), 3.5)

	# Line cook at the pass (behind the counter)
	var cook := Node3D.new()
	cook.set_script(load("res://scripts/venues/ambient_dancer.gd"))
	cook.model_path = COOK
	cook.anims_path = COOK_ANIM
	cook.clip = "ual1_Idle_Talking"
	cook.face_yaw_deg = 180.0
	cook.height_m = 1.78
	add_child(cook)
	cook.position = Vector3(2.2, PORCH, -3.5)

	# Waiter wandering between tables
	var _waiter := VenueUtils.npc(self, "restaurant_waiter", Vector3(3, 0, 3), 200.0, "Waiter Nat",
		["Welcome! Lung Kit's special today is the seafood noodles.",
		"Take a seat anywhere — I'll bring water right over."],
		{"prompt": "Chat with the waiter", "wander": true, "wander_radius": 3.5})

	# Kitchen counter — order food
	var counter := Node3D.new()
	counter.set_script(load("res://scripts/venues/shop_counter.gd"))
	counter.position = Vector3(2.2, PORCH, -2.2)
	counter.title = "Lung Kit's Kitchen"
	counter.prompt = "Order hot food"
	counter.items = [
		{"id": "noodles", "label": "Seafood Noodles", "price": 14, "icon": "res://assets/sprites/items/icon_noodles.png", "kind": "consumable"},
		{"id": "mango", "label": "Fresh Mango", "price": 6, "icon": "res://assets/sprites/items/icon_mango.png", "kind": "consumable"},
		{"id": "water", "label": "Bottled Water", "price": 4, "icon": "res://assets/sprites/items/icon_water.png", "kind": "consumable"},
		{"id": "cocktail", "label": "Coconut Cocktail", "price": 10, "icon": "res://assets/sprites/items/icon_cocktail.png", "kind": "consumable"},
	]
	add_child(counter)
