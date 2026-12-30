class_name Story
## The story scenes (rules/data/story.json), shown as cards by ui/story_card.gd. A scene is queued when
## its moment comes and plays the next time the hero stands on the map; Memories (ui/pause.gd) plays any
## of them again.
##   Story.queue("memory_dawn")          play it when the map is next free
##   await Story.play("memory_dawn", self)
## State in Game.flags: "story_queue": [ids], "seen:<id>": true once it ended (or was skipped),
## "memory:<stone>": true, or "missed" for a Stone taken before this save had memories.

## The playtest robot turns this off: scenes stay queued and nothing covers the map.
static var on_map := true


static func scene(id: String) -> Dictionary:
	return RulesData.get_file("story").get("scenes", {}).get(id, {})


static func seen(id: String) -> bool:
	return Game.flags.get("seen:" + id, false)


static func on_stone(stone: String) -> void:
	queue("memory_" + stone)


static func queue(id: String) -> void:
	var q: Array = Game.flags.get_or_add("story_queue", [])
	if not scene(id).is_empty() and not seen(id) and id not in q:
		q.append(id)


## The scene that should play now, or "".
static func next_due() -> String:
	var q: Array = Game.flags.get("story_queue", [])
	return q[0] if not q.is_empty() else ""


## Plays every queued scene, one after another, over `host`.
static func play_due(host: Node) -> void:
	while on_map and is_instance_valid(host) and host.is_inside_tree() and next_due() != "":
		await play(next_due(), host)


## Plays one scene over `host` and marks it seen when it ends, so a quit half way plays it again.
## `replay`: its choices change nothing.
static func play(id: String, host: Node, replay := false) -> void:
	var s := scene(id)
	var tune := Audio.track
	if s.has("sfx"):
		Audio.play_sfx(s["sfx"])
	if s.has("music"):
		Audio.play_music(s["music"])
	var card := StoryCard.new()
	card.lines = lines(id)
	card.replay = replay
	host.add_child(card)
	await card.finished
	if s.has("music"):
		Audio.play_music(tune)
	Game.flags["seen:" + id] = true
	if id.begins_with("memory_"):
		Game.flags["memory:" + id.trim_prefix("memory_")] = true
	Game.flags.get("story_queue", []).erase(id)


## A scene's lines with the names filled in. A memory starts with the relic card (main_quest.json).
static func lines(id: String) -> Array:
	var out := []
	if id.begins_with("memory_"):
		var stone := id.trim_prefix("memory_")
		var words := {"relic": Names.the_stone(stone), "count": maxi(1, Game.stones.find(stone) + 1)}
		for card in Quests.story("relic", words):
			out.append({"who": card[0].left(1).to_upper() + card[0].substr(1), "say": card[1]})
	for l: Dictionary in scene(id).get("lines", []):
		l = l.duplicate()
		for k in ["say", "who", "voice"]:
			if l.has(k):
				l[k] = fill(l[k])
		if l.has("choice"):
			l["choice"] = l["choice"].map(fill)
		out.append(l)
	return out


static func fill(text: String) -> String:
	return text.format(Names.WORDS).format({"hero": Game.flags.get("hero_name", "Wanderer")})


## For Memories: [{id, title, unread}] of every scene seen or missed, in story order.
static func entries() -> Array:
	var out := []
	for id: String in RulesData.get_file("story").get("scenes", {}):
		var missed: bool = str(Game.flags.get("memory:" + id.trim_prefix("memory_"), "")) == "missed"
		if seen(id) or missed:
			out.append({"id": id, "title": scene(id).get("title", id), "unread": not seen(id)})
	return out


## After loading: Stones from before there were memories are "missed" (unread), not all played at once.
static func mark_missed() -> void:
	for s in Game.stones:
		if not Game.flags.has("memory:" + s) and "memory_" + s not in Game.flags.get("story_queue", []):
			Game.flags["memory:" + s] = "missed"
