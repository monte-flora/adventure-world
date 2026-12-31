class_name Pack
## What the Lanternbearer carries, for the pack screen (ui/pack_page.gd), and the two things he can use anywhere, caves
## too: a Bitter Tonic mends hearts, Blade Oil makes the sword bite deeper for a while (user, 2026-12-31).
## Used from the pack, or with the `use` button (R2) for the one set there: Game.flags["quick"]. Counts are Vitals'.

const TONIC_MENDS := 2             # hearts
const OIL_SECONDS := 60.0          # of play, not of pausing
const OIL_BONUS := 1               # sword damage while it burns
const CARRY := 5                   # of each thing he can use
const USABLE := ["tonic", "oil"]
## The slots of the pack, in order: id -> [name, what it is].
const THINGS := {
	"blade": ["", ""],
	"lantern": ["Lantern", "Sword hits fill it with light, up to {n} charges. Stand still and hold {heal}: one charge mends a heart."],
	"tonic": ["Bitter Tonic", "Mends 2 hearts. Tamsin sells it, and some chests hold one."],
	"oil": ["Blade Oil", "The sword bites deeper for a minute. Tamsin sells it."],
	"sun_ore": ["Sun Ore", "Metal with light in it. The smith needs it to make the blade stronger."],
	"shard": ["Heart Shard", "Four of them make one more heart."],
}


static func thing_name(id: String) -> String:
	return Forge.blade_name() if id == "blade" else THINGS[id][0]


static func about(id: String) -> String:
	if id == "blade":
		var more := Forge.problem()
		return "Damage %d. %s" % [Forge.sword_damage(), "The smith can make it stronger now." if more == "" else "To make it stronger: " + more.to_lower() if Forge.tier() < 3 else more]
	return Controls.words(THINGS[id][1].replace("{n}", str(int(Vitals.lumen_max()))))


## How many of it: charges in the lantern, shards toward the next heart. -1: not a thing you count.
static func amount(id: String) -> int:
	match id:
		"blade": return -1
		"lantern": return Vitals.lumen_charges()
		"shard": return Vitals.shards_toward_next_heart()
	return Vitals.count(id)


## Why it can't be used now, or "".
static func use_problem(id: String) -> String:
	if id not in USABLE:
		return "Not a thing to use."
	if Vitals.count(id) < 1:
		return "You have none."
	if id == "tonic" and Game.hearts >= Game.max_hearts:
		return "You are not hurt."
	if id == "oil" and oil_left() > 0.0:
		return "The blade is oiled already."
	return ""


static func use(id: String) -> bool:
	if use_problem(id) != "":
		return false
	Vitals.take(id, 1)
	if id == "tonic":
		Vitals.heal(TONIC_MENDS)
	else:
		Game.flags["oil"] = OIL_SECONDS
		Game.changed.emit()
	return true


## The one R2 uses: the one he set, or the other when he is out of it. "": he has neither.
static func quick() -> String:
	var first: String = Game.flags.get("quick", USABLE[0])
	for id in [first] + USABLE:
		if Vitals.count(id) > 0:
			return id
	return ""


static func set_quick(id: String) -> void:
	if id in USABLE:
		Game.flags["quick"] = id


static func oil_left() -> float:
	return float(Game.flags.get("oil", 0.0))


static func oil_bonus() -> int:
	return OIL_BONUS if oil_left() > 0.0 else 0


## The oil burns down as he plays (Game.tick).
static func tick(seconds: float) -> void:
	if Game.flags.has("oil"):
		Game.flags["oil"] = oil_left() - seconds
		if oil_left() <= 0.0:
			Game.flags.erase("oil")


## Room for one more? (Things he can't use have no end.)
static func room(id: String) -> bool:
	return id not in USABLE or Vitals.count(id) < CARRY


## Its picture, w px square, or its name in small letters until one is painted (art/ui/items/<id>.png).
static func picture(id: String, w: float) -> Control:
	var p := "res://art/ui/items/%s.png" % id
	if ResourceLoader.exists(p):
		var t := TextureRect.new()
		t.texture = load(p)
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.size = Vector2(w, w)
		return t
	var l := UiStyle.label(id.replace("_", " "), "small", UiStyle.INK6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.size = Vector2(w, w)
	return l
