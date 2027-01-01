extends Node3D

## An interactable counter/bar. Pressing E opens a buy menu of food/drinks
## (or the guitar at the music shop).

@export var title: String = "Shop"
@export var prompt: String = "Order food & drinks"
var items: Array = []   # set by the venue: {id, label, price, icon, kind}


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	return prompt


func interact(_player: Node) -> void:
	var menus := get_node_or_null("/root/Menus")
	if menus and menus.has_method("open_shop") and not items.is_empty():
		menus.open_shop(title, items)
