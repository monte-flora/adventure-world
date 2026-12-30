class_name Story
## The story scenes (rules/data/story.json), shown as cards by ui/story_card.gd. A scene is queued when
## its moment comes and plays the next time the hero stands on the map; Memories (ui/pause.gd) plays any
## of them again.
##   Story.queue("memory_dawn")          play it when the map is next free
##   await Story.play("memory_dawn", self)
##   await Story.play_ending(self)       the throne's choice and all of its ending that is still to come
## State in Game.flags: "story_queue": [ids], "seen:<id>": true once it ended (or was skipped),
## "memory:<stone>": true, or "missed" for a Stone taken before this save had memories.

## What follows each choice at the throne. After Mercy, Emberhold and "ending_mercy_final" are on the map.
const ENDINGS := {"kill": ["ending_kill"], "seal": ["ending_seal"],
	"mercy": ["ending_mercy", "ending_mercy_days", "ending_mercy_morning"]}

## The voice speaks at the first waystone you touch while you hold exactly this many Stones.
const VOICE := {2: "voice_1", 4: "voice_2", 6: "voice_3"}
## The lantern's weight: seconds to take it up in the morning, and how much wider it burns for each Stone.
## It is never felt in walking, jumping or fighting.
const HOLD := 0.4
const HOLD_PER_STONE := 0.25
const GROWS := 0.05
const WIDE := 1.1                       # for good, once you held it high for the voice (voice_3)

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


static func on_waystone() -> void:
	queue(VOICE.get(Game.stones.size(), ""))


## Shadowfall: each shadow Mine you come back from has woken its shrine, and it shows one more thing.
static func on_shrines() -> void:
	if not Game.flags.has("shadow_king_beaten"):
		for i in shrines():
			queue("vision_%d" % (i + 1))


static func shrines() -> int:
	return Game.flags.keys().filter(func(f): return f.begins_with("cave_done:shadow/")).size()


## How many times wider than its own radius the hero's lantern burns (light/light.gd, HeroTop).
static func lantern_gain() -> float:
	return (1.0 + GROWS * Game.stones.size()) * (WIDE if Game.flags.has("lantern_wide") else 1.0)


## On Continue: the lantern is taken up again. The morning after Ser Aldric carried it is the lightest.
## After Mercy it hangs at the Beacon, and there is nothing to take up.
static func morning(host: Node) -> void:
	if ending() == "mercy":
		return
	var his: bool = Game.flags.has("aldric_carried") and not seen("morning_aldric") and not seen("night_at_gate")
	await play("morning_aldric" if his else "morning", host)


## The scene that should play now, or "".
static func next_due() -> String:
	var q: Array = Game.flags.get("story_queue", [])
	return q[0] if not q.is_empty() else ""


## Plays every queued scene, one after another, over `host`.
static func play_due(host: Node) -> void:
	if host.get_children().any(func(c): return c is StoryCard):
		return                                  # one is open: it plays the rest after it
	while on_map and is_instance_valid(host) and host.is_inside_tree() and next_due() != "":
		await play(next_due(), host)


## Plays one scene over `host` and marks it seen when it ends, so a quit half way plays it again.
## `replay`: its choices change nothing.
static func play(id: String, host: Node, replay := false) -> void:
	var s := scene(id)
	var tune := Audio.track
	if s.has("sfx"):
		Audio.play_sfx(s["sfx"], s.get("pitch", 1.0))
	if s.has("music"):
		if s["music"] == "":
			Audio.stop_music(1.5)
		Audio.play_music(s["music"])
	var card := StoryCard.new()
	card.lines = lines(id)
	card.replay = replay
	card.over = s.get("over", 1.0)
	card.quiet = s.get("quiet", false)
	host.add_child(card)
	await card.finished
	if s.has("music"):
		Audio.play_music(tune)
	Game.flags["seen:" + id] = true
	if id.begins_with("memory_"):
		Game.flags["memory:" + id.trim_prefix("memory_")] = true
	Game.flags.get("story_queue", []).erase(id)
	if not replay:
		for e in s.get("do", []):
			Conversation.apply(e)


## The ending chosen at the throne ("kill", "seal", "mercy"), or "".
static func ending() -> String:
	for e in ENDINGS:
		if Game.flags.has("ending:" + e):
			return e
	return ""


## Once the crown is off: the next scene still to come, or "".
static func ending_due() -> String:
	if not Game.flags.get("shadow_king_beaten", false):
		return ""
	if ending() == "":
		return "throne_choice"
	for id in ENDINGS[ending()]:
		if not seen(id):
			return id
	return ""


## Saves before each scene, so quitting in the middle comes back to it (ui/title.gd, Continue).
static func play_ending(host: Node) -> void:
	Game.hearts = Game.max_hearts
	Game.save()
	while is_instance_valid(host) and host.is_inside_tree() and ending_due() != "":
		await play(ending_due(), host)
		Game.save()


## The choice is open again, and every ending still to be told.
static func take_back_ending() -> void:
	for e in ENDINGS:
		Game.flags.erase("ending:" + e)
		for id in ENDINGS[e]:
			Game.flags.erase("seen:" + id)
	for f in ["epilogue_maera", "the_end", "seen:ending_mercy_final"]:
		Game.flags.erase(f)
	Game.flags.get("quests", {}).erase("epilogue")


## A scene's lines with the names filled in. A memory starts with the relic card (main_quest.json).
static func lines(id: String) -> Array:
	var out := []
	if id.begins_with("memory_"):
		var stone := id.trim_prefix("memory_")
		var words := {"relic": Names.the_stone(stone), "count": maxi(1, Game.stones.find(stone) + 1)}
		for card in Quests.story("relic", words):
			out.append({"who": card[0].left(1).to_upper() + card[0].substr(1), "say": card[1]})
		var more: Dictionary = RulesData.get_file("story").get("relic_lines", {})
		if more.has(str(words["count"])):
			out.append({"say": more[str(words["count"])]})
	return out + _filled(scene(id).get("lines", []))


static func _filled(raw: Array) -> Array:
	var out := []
	for l: Dictionary in raw:
		var conds = l.get("if", [])
		if not (conds if conds is Array else [conds]).all(func(c): return Conversation.check_condition(c, false)):
			continue
		l = l.duplicate()
		if l.has("hold") and not l.has("seconds"):
			l["seconds"] = HOLD + HOLD_PER_STONE * Game.stones.size()
		if l.has("then"):
			l["then"] = l["then"].map(_filled)
		for k in ["say", "who", "voice", "words"]:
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
		if scene(id).get("listed", true) and (seen(id) or missed(id)):
			out.append({"id": id, "title": scene(id).get("title", id), "unread": not seen(id)})
	return out


## A memory from before there were memories, or a time that has gone by: the voice's, a shrine's once the
## King has fallen, the Last Forge's when the blade was made without it.
static func missed(id: String) -> bool:
	if id in VOICE.values():
		return Game.stones.size() > VOICE.find_key(id) and id not in Game.flags.get("story_queue", [])
	if id.begins_with("vision_"):
		return Game.flags.has("shadow_king_beaten") and shrines() >= int(id.trim_prefix("vision_")) and id not in Game.flags.get("story_queue", [])
	if id == "last_forge":
		return Game.flags.has("sunfang") and id not in Game.flags.get("story_queue", [])
	return str(Game.flags.get("memory:" + id.trim_prefix("memory_"), "")) == "missed"


## After loading: Stones from before there were memories are "missed" (unread), not all played at once.
static func mark_missed() -> void:
	for s in Game.stones:
		if not Game.flags.has("memory:" + s) and "memory_" + s not in Game.flags.get("story_queue", []):
			Game.flags["memory:" + s] = "missed"
