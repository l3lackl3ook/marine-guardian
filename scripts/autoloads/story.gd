extends Node

## The one place that knows how far the story is. The world reports events, a
## step ends when its needs are met, and everything else reads from here.
## StoryTable holds the words and the rules; this holds the state.

signal changed()
signal chapter_started(index: int)
signal clue_found(id: String)
signal quest_started(id: String)
signal quest_finished(id: String)
signal progressed(text: String)

var step := 0
var side := {}
var counts := {}
var choices := {}
var clues: Array[String] = []
var found := {}


# --- Reading -------------------------------------------------------------

func is_finished() -> bool:
	return step >= StoryTable.MAIN.size()


func current() -> Dictionary:
	return {} if is_finished() else StoryTable.MAIN[step]


func at(id: String) -> bool:
	return current().get("id", "") == id


func past(id: String) -> bool:
	for i in StoryTable.MAIN.size():
		if StoryTable.MAIN[i]["id"] == id:
			return step > i
	push_error("Story has no step called %s" % id)
	return false


func chapter() -> int:
	return StoryTable.CHAPTERS.size() if is_finished() else int(current()["chapter"])


func chapter_title() -> String:
	if is_finished():
		return "Free exploration"
	return ("Chapter %d  ·  " % chapter() if chapter() > 0 else "Prologue  ·  ") + StoryTable.CHAPTERS[chapter()]


func goal() -> String:
	if is_finished():
		return "The reef is loud again. Explore Banhad Bay as you like."
	return _goal_of("main")


func side_goal(quest: String) -> String:
	return "Done" if is_side_done(quest) else _goal_of(quest)


func is_side_done(quest: String) -> bool:
	return _step_of(quest).is_empty()


## Whether calling this person moves the story on.
func answers_by_phone(who: String) -> bool:
	return current().get("by_phone", false) and needs("talk:" + who)


## Every event the player could make happen now, main story first.
func wanted() -> Array[String]:
	var events: Array[String] = []
	for track in _tracks():
		events.append_array(unmet(track))
	return events


func unmet(track := "main") -> Array[String]:
	var events: Array[String] = []
	var need: Dictionary = _step_of(track).get("need", {})
	for event: String in need:
		if _count(track, event) < int(need[event]):
			events.append(event)
	return events


func needs(event: String) -> bool:
	return event in wanted()


func _tracks() -> Array[String]:
	var tracks: Array[String] = ["main"]
	for quest: String in side:
		tracks.append(quest)
	return tracks


func _step_of(track: String) -> Dictionary:
	if track == "main":
		return current()
	var steps: Array = StoryTable.SIDE[track]["steps"]
	return steps[side[track]] if int(side[track]) < steps.size() else {}


func _count(track: String, event: String) -> int:
	return int(counts.get(track, {}).get(event, 0))


func _goal_of(track: String) -> String:
	var now := _step_of(track)
	var need: Dictionary = now["need"]
	var done := 0
	var total := 0
	for event: String in need:
		done += _count(track, event)
		total += int(need[event])
	return now["goal"] if total == 1 else "%s (%d/%d)" % [now["goal"], done, total]


# --- Events --------------------------------------------------------------

func report(event: String) -> void:
	for track in _tracks():
		if not event in unmet(track):
			continue
		var tally: Dictionary = counts.get_or_add(track, {})
		tally[event] = int(tally.get(event, 0)) + 1
		var now := _step_of(track)
		_note(now.get("clues", {}).get(event, ""))
		if unmet(track).is_empty():
			_finish_step(track, now)
		else:
			progressed.emit(_goal_of(track))
	changed.emit()


## An object with its own number, so a saved game knows which were taken.
func find(slot: String) -> void:
	found[slot] = true
	report("find:" + slot.get_slice("#", 0))


## Uncle Ravi's favour is about the net, so it makes no sense once that is up.
func can_offer(quest: String) -> bool:
	return StoryTable.SIDE.has(quest) and not side.has(quest) and not (quest == "fisher" and past("lift"))


func start_side(quest: String) -> void:
	if not can_offer(quest):
		return
	side[quest] = 0
	quest_started.emit(quest)
	changed.emit()


func _finish_step(track: String, done: Dictionary) -> void:
	counts.erase(track)
	_note(done.get("clue", ""))
	_give(done.get("give", {}))
	if track == "main":
		var before := chapter()
		step += 1
		if chapter() != before and not is_finished():
			chapter_started.emit(chapter())
		if done["id"] == "lift":
			report("net_lifted")
	else:
		side[track] += 1
		if _step_of(track).is_empty():
			quest_finished.emit(track)
	changed.emit()


func _note(clue: String) -> void:
	if clue != "" and not clue in clues:
		clues.append(clue)
		clue_found.emit(clue)


func _give(gifts: Dictionary) -> void:
	for gift: String in gifts:
		match gift:
			"data":
				GameManager.earn_data(gifts[gift])
			"air":
				GameManager.oxygen_capacity += gifts[gift]
			_:
				GameManager.add_consumable(gift, gifts[gift])


# --- Conversations -------------------------------------------------------

## Whether the story has a scene waiting with this person right now.
func has_scene(who: String) -> bool:
	return not _scene_with(who).is_empty()


## The scene that needs this person, or else a hint they can give.
func _scene_with(who: String) -> Dictionary:
	for track in _tracks():
		if "talk:" + who in unmet(track):
			return _step_of(track)
	for track in _tracks():
		var now := _step_of(track)
		if now.get("talk", {}).has(who) and not now["need"].has("talk:" + who):
			return now
	return {}


## Plays whatever this person has to say, then reports that they said it.
func converse(who: String, speaker: String, small_talk: PackedStringArray) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud == null:
		return
	var scene := _scene_with(who)
	if scene.is_empty():
		await hud.play(script_for(_idle_words(who, small_talk), who, speaker))
		return
	var question: Dictionary = scene.get("ask", {}).get(who, {})
	await play(scene["talk"][who], question, who, speaker)
	report("talk:" + who)


## Lines, then a question if there is one, then the reply to the answer.
func play(lines: Array, question := {}, who := "khem", speaker := "Khem") -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	var script := script_for(lines, who, speaker)
	if question.is_empty():
		await hud.play(script)
		return
	var options: Array = question["options"]
	var labels := PackedStringArray()
	for option: Dictionary in options:
		labels.append(option["label"])
	var picked: Dictionary = options[await hud.play(script, labels)]
	choices[question["id"]] = picked["id"]
	await hud.play(script_for(picked["reply"], who, speaker))


func _idle_words(who: String, small_talk: PackedStringArray) -> Array:
	var words := Array(small_talk)
	for entry: Array in StoryTable.SMALL_TALK.get(who, []):
		if chapter() >= int(entry[0]):
			words = entry[1]
	return words


## Turns table lines into {who, name, text}, dropping lines for other choices.
func script_for(lines: Array, who: String, speaker: String) -> Array[Dictionary]:
	var script: Array[Dictionary] = []
	for raw: String in lines:
		var text := raw
		if text.begins_with("["):
			var rule := text.get_slice("]", 0).trim_prefix("[")
			if choices.get(rule.get_slice("=", 0), "") != rule.get_slice("=", 1):
				continue
			text = text.substr(text.find("]") + 1).strip_edges()
		var said := {"who": who, "name": speaker, "text": text}
		var voice := {"K: ": "khem", "S: ": "sorn", "R: ": "fisher", "B: ": buddy(), "-: ": ""}
		for mark: String in voice:
			if text.begins_with(mark):
				said = {"who": voice[mark], "name": StoryTable.NAMES.get(voice[mark], ""), "text": text.substr(3)}
		if who == "buddy" and said["who"] == "buddy":
			said = {"who": buddy(), "name": StoryTable.NAMES[buddy()], "text": text}
		script.append(said)
	return script


func buddy() -> String:
	return GameManager.active_companion if GameManager.has_companion() else "wut"


# --- Saving --------------------------------------------------------------

func snapshot() -> Dictionary:
	return {"step": current().get("id", "end"), "side": side, "counts": counts,
		"choices": choices, "clues": clues, "found": found}


func restore(data: Dictionary) -> void:
	step = StoryTable.MAIN.size()
	for i in StoryTable.MAIN.size():
		if StoryTable.MAIN[i]["id"] == data["step"]:
			step = i
	side = {}
	for quest: String in data["side"]:
		side[quest] = int(data["side"][quest])
	counts = data["counts"].duplicate(true)
	choices = data["choices"].duplicate()
	found = data["found"].duplicate()
	clues.assign(data["clues"])
	changed.emit()


func reset() -> void:
	restore({"step": StoryTable.MAIN[0]["id"], "side": {}, "counts": {}, "choices": {}, "clues": [], "found": {}})
