class_name Quests
## Quests: the main quest (rules/data/main_quest.json, one Light Stone per chapter) and side quests
## (rules/data/quests.json). A step is done by talking (dialogue does advance_quest) or by its goal,
## which other areas report with Quests.event("cave:home"), event("defeat:woods:skeleton"),
## event("lookout:frost"), event("found:ash"), event("portal"), event("castle"), event("king").
## The map reports defeat, lookout (its waystone) and portal, a cave cave:, boss/boss.gd castle and king.
## stones:N, has:ITEM:N, stone:ID and done:CAVE FILE goals are checked by themselves. Rewards: gold, arrows, sun_ore, shard,
## sigil; a chapter's 'relic' is the Light Stone it gives (Game.take_stone), unless
## it is 'found': the Dawnstone lies in the Vigil's last chamber (Cave.win_treasure).
## State: Game.flags["quests"] = {id: step number, or -1 when done}, ["quest_kills"] = {id: n}.

const DONE := -1


static func _all() -> Dictionary:
	var out: Dictionary = RulesData.get_file("main_quest").get("quests", {}).duplicate()
	out.merge(RulesData.get_file("quests").get("quests", {}))
	return out


static func quest(id: String) -> Dictionary:
	return _all().get(id, {})


static func _state() -> Dictionary:
	if not Game.flags.has("quests"):
		Game.flags["quests"] = {}
	return Game.flags["quests"]


## "new", "active" or "done".
static func status(id: String) -> String:
	if not _state().has(id):
		return "new"
	return "done" if int(_state()[id]) == DONE else "active"


## The step you are on (0 is the first), or -1 if the quest isn't active.
static func step(id: String) -> int:
	return int(_state()[id]) if status(id) == "active" else -1


static func steps(id: String) -> Array:
	return quest(id).get("steps", [])


static func _step_dict(id: String, n: int) -> Dictionary:
	var s = steps(id)[n]
	return s if typeof(s) == TYPE_DICTIONARY else {"text": s}


static func step_text(id: String) -> String:
	return str(_step_dict(id, step(id)).get("text", "")).format(Names.WORDS) if status(id) == "active" else ""


## Where the quest log's arrow points for the step you're on ("person:maera", "land:woods"...).
static func step_target(id: String) -> String:
	return _step_dict(id, step(id)).get("to", "") if status(id) == "active" else ""


## The main story waits for a talk with this person: the step you are on sends you to them, or they give the chapter
## you have just begun and you never spoke (Maera on the first evening).
static func waits_for(person_id: String) -> bool:
	for id in active():
		if is_main(id) and (step_target(id) == "person:" + person_id
				or (step(id) == 0 and quest(id).get("giver", "") == person_id and not Game.flags.has("met:" + person_id))):
			return true
	return false


static func active() -> Array:
	return _all().keys().filter(func(id): return status(id) == "active")


## The quest log: [{id, title, text, done, main}], quests you are on first (main quest on top),
## then the ones you finished. text is the step you are on ("" when done).
static func log_entries() -> Array:
	var on := []
	var done := []
	for id in _all():
		var s := status(id)
		if s == "new":
			continue
		var e := {"id": id, "title": quest(id).get("title", id), "text": step_text(id), "done": s == "done", "main": is_main(id)}
		(done if e.done else on).append(e)
	on.sort_custom(func(a, b): return a.main and not b.main)
	return on + done


static func is_main(id: String) -> bool:
	return quest(id).get("main", false)


## Starts the main quest at the beginning of a new game.
static func start_main() -> void:
	start(RulesData.get_file("main_quest").get("first", ""))


static func start(id: String) -> bool:
	if quest(id).is_empty() or status(id) != "new":
		return false
	_state()[id] = 0
	Game.flags.get_or_add("quest_kills", {})[id] = 0
	Game.changed.emit()
	check_goals()
	return true


## The step you are on is done. The last step finishes the quest.
static func advance(id: String) -> bool:
	if status(id) != "active":
		return false
	var n := step(id) + 1
	if n >= steps(id).size():
		return finish(id)
	_state()[id] = n
	Game.flags.get_or_add("quest_kills", {})[id] = 0
	Game.changed.emit()
	check_goals()
	return true


## The chapter after `id`: the first in the story's order that isn't done. A save from when the Mere came
## before Hollowcrown finishes the two in its own order, then the Wintermarch.
static func _next_chapter(id: String) -> String:
	if not quest(id).has("next"):
		return ""
	var c: String = RulesData.get_file("main_quest").get("first", "")
	while status(c) == "done" and quest(c).has("next"):
		c = quest(c)["next"]
	return c


## On Continue: a save from before the main quest started by itself gets it now; one where the Shadow
## King has fallen has nothing of it open.
static func catch_up() -> void:
	if Game.flags.get("shadow_king_beaten", false):
		king_fell()
	else:
		start_main()
		check_goals()                                 # a step that is new since the save may be done already


## The main quest is over. Stones can be had without their chapters, so one may still be open: it closes
## with no reward.
static func king_fell() -> void:
	event("king")
	for id in active():
		if is_main(id) and id != "epilogue":
			_state()[id] = DONE
	_state()["main_gate"] = DONE
	Game.changed.emit()


## What the steps you are on ask you to defeat: [[land, kind or "any"], ...].
static func hunts() -> Array:
	var out := []
	for id in active():
		var g: PackedStringArray = str(_step_dict(id, step(id)).get("goal", "")).split(":")
		if g[0] == "defeat":
			out.append([g[1], g[2]])
	return out


## Ends a quest: its reward, its Light Stone, and the next chapter starts.
static func finish(id: String) -> bool:
	if status(id) != "active":
		return false
	_state()[id] = DONE
	var q := quest(id)
	give_reward(q.get("reward", {}))
	if q.has("relic") and not q.get("found", false):
		Game.take_stone(q["relic"])
	Game.changed.emit()
	start(_next_chapter(id))
	check_goals()
	return true


## Gives a reward: {"gold": 20, "arrows": 5, "sun_ore": 1, "shard": 1, "sigil": "keen_edge"}.
static func give_reward(r: Dictionary) -> void:
	for k in r:
		if k == "sigil":
			Sigils.gain(r[k])
		else:
			Vitals.give(k, int(r[k]))


## Something happened in the world. Returns true if it moved a quest on.
static func event(what: String) -> bool:
	var moved := false
	for id in active():
		var goal: String = _step_dict(id, step(id)).get("goal", "")
		if goal == "":
			continue
		var g := goal.split(":")
		if g[0] == "defeat" and what.begins_with("defeat:"):
			var e := what.split(":")      # defeat:LAND:KIND
			if e.size() >= 3 and e[1] == g[1] and (g[2] == "any" or g[2] == e[2]):
				var kills: Dictionary = Game.flags.get_or_add("quest_kills", {})
				kills[id] = int(kills.get(id, 0)) + 1
				if int(kills[id]) >= int(g[3]):
					advance(id)
					moved = true
		elif goal == what:
			advance(id)
			moved = true
	return check_goals() or moved


## Steps whose goal is something you hold or did (stones:N, has:ITEM:N, stone:ID, done:FILE) are done as soon as it's true.
static func check_goals() -> bool:
	for id in active():
		var g: PackedStringArray = str(_step_dict(id, step(id)).get("goal", "")).split(":")
		if (g[0] == "stones" and Game.stones.size() >= int(g[1])) \
				or (g[0] == "has" and g.size() == 3 and Vitals.count(g[1]) >= int(g[2])) \
				or (g[0] == "stone" and g[1] in Game.stones) \
				or (g[0] == "done" and Game.flags.get("cave_done:" + g[1], false)):
			advance(id)
			return true
	return false


## Story cards: [[title, words, picture], ...] with {hero}, {relic} and {count} filled in.
static func story(which: String, words := {}) -> Array:
	var w := {"hero": Game.flags.get("hero_name", "Wanderer"), "count": Game.stones.size()}
	w.merge(Names.WORDS)
	w.merge(words, true)
	var out := []
	for card in RulesData.get_file("main_quest").get("story", {}).get(which, []):
		out.append([card[0].format(w), card[1].format(w), card[2]])
	return out
