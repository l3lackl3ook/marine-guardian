extends Node

## Persistent game state across scene loads: photo encyclopedia, research data,
## current objective, and where the player should spawn in the hub.

signal photo_taken(species_id: String, is_new: bool)
signal photos_changed()
signal data_changed(amount: int)
signal time_changed(day: int, hour: float)
signal new_day(day: int)
signal inventory_changed()
signal contacts_changed()
signal affinity_changed(npc_id: String, level: int)

# --- Audio asset paths (resolved once, used by every scene) ---------------
const MUSIC_EXPLORE := "res://assets/audio/music/music_exploration_exploration_theme.mp3"
const AMB_OCEAN := "res://assets/audio/ambient/ambient_beach_ocean_waves.mp3"
const AMB_UNDERWATER := "res://assets/audio/ambient/ambient_underwater_underwater_ambience.mp3"
const SFX_SHUTTER := "res://assets/audio/sfx/ui/ui_photo_shutter.mp3"
const SFX_OXY_LOW := "res://assets/audio/sfx/player/player_oxygen_low.mp3"
const SFX_SPLASH := "res://assets/audio/sfx/player/player_dive_splash.mp3"
const SFX_FOOTSTEP := "res://assets/audio/sfx/player/player_footstep_sand.mp3"
const SFX_BOAT := "res://assets/audio/sfx/environment/environment_boat_engine.mp3"
const SFX_CLICK := "res://assets/audio/sfx/ui/ui_ui_click.mp3"

# Nightlife / food / music audio (new venues).
const MUSIC_CLUB := "res://assets/audio/music/music_nightlife_club_party.mp3"
const MUSIC_KARAOKE := "res://assets/audio/music/music_karaoke_karaoke_song.mp3"
const AMB_CLUB := "res://assets/audio/ambient/ambient_nightclub_club_crowd.mp3"
const SFX_EAT := "res://assets/audio/sfx/player/player_eat_bite.mp3"
const SFX_DRINK := "res://assets/audio/sfx/player/player_drink_gulp.mp3"
const SFX_GUITAR := "res://assets/audio/sfx/player/player_guitar_strum.mp3"
const SFX_CAT_AFFECTION := "res://assets/audio/sfx/animals/cat_soft_mew.wav"
const SFX_DOG_AFFECTION := "res://assets/audio/sfx/animals/dog_happy_bark.wav"
const GUITAR_TRACKS := {
	"Acoustic": "res://assets/audio/music/music_guitar_guitar_acoustic.mp3",
	"Rock": "res://assets/audio/music/music_guitar_guitar_rock.mp3",
	"Chill": "res://assets/audio/music/music_guitar_guitar_chill.mp3",
}

# --- Scene paths ----------------------------------------------------------
const SCENE_HUB := "res://scenes/game_world.tscn"
const SCENE_SEA := "res://scenes/sea.tscn"
const SCENE_REEF := "res://scenes/reef.tscn"
const SCENE_INTERIOR := "res://scenes/research_interior.tscn"
const SCENE_MENU := "res://scenes/main.tscn"

# Whichever avatar (Khem on foot OR the boat) the camera is currently following.
# The minimap and menus use this so the map stays centered on the active vehicle.
var active_avatar: Node3D = null

# Reef species — the collection set for the first dive site (Banhad Bay).
# fact = real-world Thai marine life education.
# thai = Thai common name (flavor), latin = scientific name, rarity drives the
# album chip color, habitat is shown on the collector's notebook page.
const ALBUM_VOLUME := {
	"vol": 1,
	"name": "Banhad Bay",
	"subtitle": "Andaman Coast Field Journal",
}

const SPECIES: Dictionary = {
	"clownfish": {
		"name": "Clownfish",
		"thai": "Pla Karn Toon",
		"latin": "Amphiprion ocellaris",
		"rarity": "Common",
		"habitat": "Anemone Gardens",
		"model": "res://assets/props/misc/fish_clownfish.glb",
		"length": 0.30,
		"yaw": 180.0,
		"fact": "Clownfish live among the stinging tentacles of sea anemones, protected by a special mucus. They are common around Thailand's Andaman reefs.",
	},
	"bluetang": {
		"name": "Blue Tang",
		"thai": "Pla Khi Tang Bet Fa",
		"latin": "Paracanthurus hepatus",
		"rarity": "Common",
		"habitat": "Coral Slopes",
		"model": "res://assets/props/misc/fish_bluetang.glb",
		"length": 0.48,
		"fact": "Blue tangs feed mostly on plankton drifting past the reef. When threatened they raise a sharp spine on each side of the tail.",
	},
	"parrotfish": {
		"name": "Parrotfish",
		"thai": "Pla Nok Kaew",
		"latin": "Scarus ghobban",
		"rarity": "Uncommon",
		"habitat": "Reef Flats",
		"model": "res://assets/props/misc/fish_parrotfish.glb",
		"length": 0.72,
		"fact": "Parrotfish nibble coral with beak-like teeth and produce fine white sand — a big one can make hundreds of kilograms a year.",
	},
	"angelfish": {
		"name": "Emperor Angelfish",
		"thai": "Pla Sinsamut Jakkraphat",
		"latin": "Pomacanthus imperator",
		"rarity": "Rare",
		"habitat": "Deep Reef Walls",
		"model": "res://assets/props/misc/fish_angelfish.glb",
		"length": 0.55,
		"fact": "Young emperor angelfish look completely different from adults, with blue-and-white rings that help them hide among the reef.",
	},
	"butterflyfish": {
		"name": "Butterflyfish",
		"thai": "Pla Phi Suea",
		"latin": "Chaetodon auriga",
		"rarity": "Uncommon",
		"habitat": "Shallow Lagoons",
		"model": "res://assets/props/misc/fish_butterflyfish.glb",
		"length": 0.40,
		"fact": "Butterflyfish often swim in pairs for life and use their eye-stripe to confuse predators about which end is the head.",
	},
	"seaturtle": {
		"name": "Green Sea Turtle",
		"thai": "Tao Tanu",
		"latin": "Chelonia mydas",
		"rarity": "Legendary",
		"habitat": "Open Bay & Seagrass",
		"model": "res://assets/props/misc/fish_seaturtle.glb",
		"length": 1.35,
		"flaps": true,
		"fact": "Green sea turtles nest on Thai beaches and can hold their breath for hours while they rest. They are an endangered species protected by Thai law.",
	},
}

const RARITY_COLORS := {
	"Common": Color(0.45, 0.72, 0.45),
	"Uncommon": Color(0.30, 0.62, 0.78),
	"Rare": Color(0.72, 0.48, 0.85),
	"Legendary": Color(0.95, 0.70, 0.25),
}

var discovered: Dictionary = {}      # species_id -> true
var research_data: int = 80          # spendable currency (gear, food, drinks, guitar)

# --- Stamina --------------------------------------------------------------
# Khem tires when he sprints and dashes; eating and drinking restore it.
signal stamina_changed(current: float, maximum: float)
var stamina_max: float = 100.0
var stamina: float = 100.0

# --- Consumables (food & drinks) ------------------------------------------
# Catalog of everything Khem can eat/drink. `drink` picks the gulp vs bite SFX.
const CONSUMABLES := {
	"noodles": {"name": "Seafood Noodles", "icon": "res://assets/sprites/items/icon_noodles.png", "restore": 55.0, "drink": false},
	"mango": {"name": "Fresh Mango", "icon": "res://assets/sprites/items/icon_mango.png", "restore": 30.0, "drink": false},
	"pet_treat": {"name": "Island Pet Treat", "icon": "res://assets/sprites/items/icon_mango.png", "restore": 0.0, "drink": false, "pet_treat": true},
	"beer": {"name": "Cold Beer", "icon": "res://assets/sprites/items/icon_beer.png", "restore": 22.0, "drink": true},
	"cocktail": {"name": "Tropical Cocktail", "icon": "res://assets/sprites/items/icon_cocktail.png", "restore": 26.0, "drink": true},
	"water": {"name": "Bottled Water", "icon": "res://assets/sprites/items/icon_water.png", "restore": 18.0, "drink": true},
}
# Carried food/drinks: [{id, name, icon, restore, drink, count}]
var consumables: Array = [
	{"id": "water", "name": "Bottled Water", "icon": "res://assets/sprites/items/icon_water.png", "restore": 18.0, "drink": true, "count": 2},
	{"id": "mango", "name": "Fresh Mango", "icon": "res://assets/sprites/items/icon_mango.png", "restore": 30.0, "drink": false, "count": 1},
	{"id": "pet_treat", "name": "Island Pet Treat", "icon": "res://assets/sprites/items/icon_mango.png", "restore": 0.0, "drink": false, "pet_treat": true, "count": 3},
]

# Where the player appears when (re)entering the hub — on the island, on solid
# ground in front of the pier (never out over the water).
var hub_spawn: Vector3 = Vector3(0, 0, -10)

# Oxygen capacity (seconds of dive time) — upgradeable later.
var oxygen_capacity: float = 130.0
var oxygen_drain: float = 0.7   # per second underwater (lower = easier)

# Day / time of day. Starts at 08:00 on Day 1. One in-game hour ≈ 25 real
# seconds, so a full day is ~10 minutes. Sleeping skips to the next morning.
var day: int = 1
var time_of_day: float = 8.0
var time_speed: float = 1.0 / 25.0   # in-game hours per real second
var clock_running: bool = true

# Inventory: gear Khem carries. The oxygen tank must be EQUIPPED before diving.
var inventory: Array = [
	{"id": "underwater_camera", "name": "Underwater Camera", "desc": "Snap photos of marine life. Always ready.", "equipped": true, "equipable": false},
	{"id": "oxygen_tank", "name": "Oxygen Tank", "desc": "Holds your air supply. Equip this before you dive!", "equipped": false, "equipable": true},
	{"id": "dive_fins", "name": "Dive Fins", "desc": "Help you swim. Already on your feet.", "equipped": true, "equipable": false},
	{"id": "research_log", "name": "Research Log", "desc": "Records every species you photograph.", "equipped": true, "equipable": false},
]

# People Khem can call on his phone.
var contacts: Array = [
	{"id": "sorn", "name": "Dr. Sorn", "title": "Research Mentor", "line": "Stay safe out there, Khem. Bring back good data — and watch your oxygen!"},
	{"id": "pim", "name": "Pim", "title": "Boat Coworker", "line": "Need a lift? I keep the research boat fuelled and ready at the pier!"},
	{"id": "aunty", "name": "Aunty Som", "title": "Market Vendor", "line": "Come by the market when you're back — fresh mango waiting for you!"},
]


# --- NPC affinity / relationships ----------------------------------------
# Talking to a townsperson raises their affinity. At the threshold their
# personal side quest unlocks and their contact is added to Khem's phone.
var affinity: Dictionary = {}       # npc_id -> int
var npc_friends: Dictionary = {}    # npc_id -> true once befriended


# --- Expedition companions ------------------------------------------------
# Pick ONE coworker to bring on the next trip; each gives a dive perk.
signal companion_changed(id: String)
const COMPANIONS := {
	"sun": {
		"name": "Sun", "char": "coworker_sun", "role": "Boat Skipper",
		"perk": "Runs the boat so you can dive longer (+45 oxygen).",
	},
	"wut": {
		"name": "Wut", "char": "coworker_wut", "role": "Fish Spotter",
		"perk": "Spots marine life — fish show up on your map underwater.",
	},
	"taro": {
		"name": "Taro", "char": "coworker_taro", "role": "Photographer",
		"perk": "A pro shooter — easier photos and bonus research data.",
	},
}
var active_companion: String = ""   # "", "sun", "wut", "taro"


func set_companion(id: String) -> void:
	if not COMPANIONS.has(id):
		return
	active_companion = id
	companion_changed.emit(id)
	Story.report("buddy")


func clear_companion() -> void:
	active_companion = ""
	companion_changed.emit("")


func has_companion() -> bool:
	return active_companion != "" and COMPANIONS.has(active_companion)


func companion_info() -> Dictionary:
	return COMPANIONS.get(active_companion, {})


func companion_name() -> String:
	return String(companion_info().get("name", ""))


func companion_model_path() -> String:
	var ch: String = String(companion_info().get("char", ""))
	if ch == "":
		return ""
	return "res://assets/characters/%s/%s.glb" % [ch, ch]


func companion_anims_path() -> String:
	var ch: String = String(companion_info().get("char", ""))
	if ch == "":
		return ""
	return "res://assets/characters/%s/%s_animations.tres" % [ch, ch]


func companion_oxygen_bonus() -> float:
	return 45.0 if active_companion == "sun" else 0.0


func companion_spots_fish() -> bool:
	return active_companion == "wut"


func companion_photo_bonus() -> bool:
	return active_companion == "taro"


func add_affinity(npc_id: String, amount: int = 1) -> int:
	if npc_id == "":
		return 0
	var lvl: int = int(affinity.get(npc_id, 0)) + amount
	affinity[npc_id] = lvl
	affinity_changed.emit(npc_id, lvl)
	return lvl


func affinity_level(npc_id: String) -> int:
	return int(affinity.get(npc_id, 0))


func is_friend(npc_id: String) -> bool:
	return npc_friends.get(npc_id, false)


func befriend(npc_id: String) -> void:
	npc_friends[npc_id] = true


func has_contact(contact_name: String) -> bool:
	for c in contacts:
		if c.get("name", "") == contact_name:
			return true
	return false


func add_contact(id: String, contact_name: String, title: String, line: String) -> void:
	if contact_name == "" or has_contact(contact_name):
		return
	contacts.append({"id": id, "name": contact_name, "title": title, "line": line})
	contacts_changed.emit()


func get_item(item_id: String) -> Dictionary:
	for it in inventory:
		if it.get("id", "") == item_id:
			return it
	return {}


func is_equipped(item_id: String) -> bool:
	var it := get_item(item_id)
	return it.get("equipped", false)


func set_equipped(item_id: String, value: bool) -> void:
	for it in inventory:
		if it.get("id", "") == item_id:
			it["equipped"] = value
			inventory_changed.emit()
			return


# --- Stamina --------------------------------------------------------------

func set_stamina(value: float) -> void:
	stamina = clampf(value, 0.0, stamina_max)
	stamina_changed.emit(stamina, stamina_max)


func add_stamina(amount: float) -> void:
	set_stamina(stamina + amount)


# --- Economy --------------------------------------------------------------

func earn_data(amount: int) -> void:
	research_data += amount
	data_changed.emit(research_data)


func spend_data(amount: int) -> bool:
	if research_data >= amount:
		research_data -= amount
		data_changed.emit(research_data)
		return true
	return false


# --- Consumables ----------------------------------------------------------

func consumable_count(item_id: String) -> int:
	for c in consumables:
		if c.get("id", "") == item_id:
			return int(c.get("count", 0))
	return 0


func add_consumable(item_id: String, count: int = 1) -> void:
	if not CONSUMABLES.has(item_id):
		return
	for c in consumables:
		if c.get("id", "") == item_id:
			c["count"] = int(c.get("count", 0)) + count
			inventory_changed.emit()
			return
	var d: Dictionary = CONSUMABLES[item_id].duplicate()
	d["id"] = item_id
	d["count"] = count
	consumables.append(d)
	inventory_changed.emit()


## Remove an item without applying its player-stamina effect. Pet treats use
## this path so feeding an animal cannot consume a meal intended for Khem.
func take_consumable(item_id: String) -> bool:
	for c in consumables:
		if c.get("id", "") == item_id and int(c.get("count", 0)) > 0:
			c["count"] = int(c.get("count", 0)) - 1
			inventory_changed.emit()
			return true
	return false


## Eat/drink one of an item: decrement, restore stamina, report back so the
## player can play the matching eating/drinking animation + SFX.
func consume(item_id: String) -> Dictionary:
	for c in consumables:
		if c.get("id", "") == item_id and int(c.get("count", 0)) > 0:
			if bool(c.get("pet_treat", false)):
				return {"ok": false, "reason": "pet_treat"}
			var restore: float = float(c.get("restore", 0.0))
			var info := {
				"ok": true,
				"name": String(c.get("name", "")),
				"drink": bool(c.get("drink", false)),
				"restore": restore,
			}
			c["count"] = int(c["count"]) - 1
			add_stamina(restore)
			if int(c["count"]) <= 0:
				consumables.erase(c)
			inventory_changed.emit()
			return info
	return {"ok": false}


## Add a piece of gear (e.g. the guitar bought at the music shop).
func add_gear(item_id: String, item_name: String, desc: String, equipable: bool) -> void:
	if not get_item(item_id).is_empty():
		return
	inventory.append({"id": item_id, "name": item_name, "desc": desc, "equipped": false, "equipable": equipable})
	inventory_changed.emit()


func has_gear(item_id: String) -> bool:
	return not get_item(item_id).is_empty()


func _process(delta: float) -> void:
	if not clock_running:
		return
	time_of_day += delta * time_speed
	if time_of_day >= 24.0:
		time_of_day -= 24.0
		day += 1
		new_day.emit(day)
	time_changed.emit(day, time_of_day)


func hour_string() -> String:
	return "%02d:%02d" % [int(time_of_day), int(fmod(time_of_day, 1.0) * 60.0)]


func clock_string() -> String:
	return "Day %d   %s" % [day, hour_string()]


func is_daytime() -> bool:
	return time_of_day >= 6.0 and time_of_day <= 18.5


## Lets time pass until an hour later today.
func skip_to(hour: float) -> void:
	if hour < time_of_day:
		day += 1
		new_day.emit(day)
	time_of_day = hour
	time_changed.emit(day, time_of_day)


## Sleep: advance to next morning and refresh.
func sleep() -> void:
	day += 1
	time_of_day = 7.0
	new_day.emit(day)
	time_changed.emit(day, time_of_day)


func is_night() -> bool:
	return time_of_day >= 19.0 or time_of_day < 5.0


# --- Starting, saving, going on --------------------------------------------

## Only a game begun from the menu is written to disk. Opening a scene on its
## own, as tests and the editor do, leaves the player's save alone.
var playing := false

const PIER := Vector3(3.0, 0.3, 26.0)
const WORLDS := [SCENE_HUB, SCENE_REEF, SCENE_INTERIOR]
const SAVED := ["discovered", "research_data", "stamina", "consumables", "oxygen_capacity",
	"day", "time_of_day", "inventory", "contacts", "affinity", "npc_friends",
	"active_companion", "hub_spawn"]


func _ready() -> void:
	Story.changed.connect(func() -> void: save_game.call_deferred())
	new_day.connect(func(_day: int) -> void: save_game.call_deferred())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func new_game() -> void:
	var fresh: Node = (get_script() as GDScript).new()
	restore(fresh.snapshot())
	fresh.free()
	Story.reset()
	playing = true
	go_to_scene(SCENE_HUB, 1.5)


func continue_game() -> void:
	var data := SaveFile.read()
	if data.is_empty():
		new_game()
		return
	restore(data["game"])
	Story.restore(data["story"])
	playing = true
	go_to_scene(data["scene"], 1.5)


func save_game() -> void:
	var scene := get_tree().current_scene
	if not playing or scene == null or not scene.scene_file_path in WORLDS:
		return
	var game := snapshot()
	if scene.scene_file_path == SCENE_HUB:
		var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
		var on_foot: bool = player != null and player.visible and player.is_on_floor()
		game["hub_spawn"] = player.global_position if on_foot else PIER
	var spawn: Vector3 = game["hub_spawn"]
	game["hub_spawn"] = [spawn.x, spawn.y, spawn.z]
	SaveFile.write({"scene": scene.scene_file_path, "game": game, "story": Story.snapshot()})


func snapshot() -> Dictionary:
	var data := {}
	for field: String in SAVED:
		data[field] = get(field)
	return data.duplicate(true)


func restore(data: Dictionary) -> void:
	for field: String in SAVED:
		var value: Variant = data.get(field, get(field))
		if field == "hub_spawn" and value is Array:
			value = Vector3(value[0], value[1], value[2])
		set(field, value.duplicate(true) if value is Array or value is Dictionary else value)


func record_photo(species_id: String) -> bool:
	if not SPECIES.has(species_id):
		return false
	var is_new: bool = not discovered.has(species_id)
	var bonus: int = 5 if companion_photo_bonus() else 0
	if is_new:
		discovered[species_id] = true
		research_data += 10 + bonus
		data_changed.emit(research_data)
	else:
		research_data += 2 + bonus
		data_changed.emit(research_data)
	photo_taken.emit(species_id, is_new)
	photos_changed.emit()
	Story.report("photo:any")
	Story.report("photo:" + species_id)
	return is_new


func is_discovered(species_id: String) -> bool:
	return discovered.has(species_id)


func discovered_count() -> int:
	return discovered.size()


func total_species() -> int:
	return SPECIES.size()


func species_name(species_id: String) -> String:
	if SPECIES.has(species_id):
		return SPECIES[species_id]["name"]
	return species_id.capitalize()


func species_fact(species_id: String) -> String:
	if SPECIES.has(species_id):
		return SPECIES[species_id]["fact"]
	return ""


func species_info(species_id: String) -> Dictionary:
	return SPECIES.get(species_id, {})


func rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, Color(0.6, 0.6, 0.6))


func album_complete() -> bool:
	return discovered_count() >= total_species()



func go_to_scene(path: String, min_display: float = 0.8) -> void:
	# Route through the engine-provisioned LoadingScreen autoload.
	if Engine.has_singleton("LoadingScreen"):
		pass
	var ls = get_node_or_null("/root/LoadingScreen")
	if ls and ls.has_method("change_scene"):
		ls.change_scene(path, min_display)
	else:
		get_tree().change_scene_to_file(path)
