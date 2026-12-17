class_name PlayWatch
extends Node
## Watches one cave (or castle level) while the robot plays it and writes down what a parent would
## see over the kid's shoulder: hits and what caused them, knockouts, near misses, rewards (and when),
## new things on screen. Two copies run: one before the cave's physics step (looks at where the hero
## is, so a hit can be blamed on what was there), one after (sees the hit land).

const T := 32.0
const DANGER := {"^": "spikes", "A": "spike trap", "~": "lava", "!": "fire", "J": "flame jet", "n": "shadow thorns"}
## Things worth noticing the first time a player sees them.
const NOVEL := {"z": "Zombie", "k": "Skeleton", "c": "Ember Skull", "x": "Spider", "^": "spikes",
	"A": "spike trap", "!": "fire", "~": "lava", "J": "flame jet", "n": "shadow thorns", "-": "crumbly ledge",
	"M": "steam geyser", "o": "mushroom bounce", "B": "cracked rock", "L": "lever", "G": "gate",
	"H": "ladder", "V": "vine", "R": "swinging vine", "P": "moving platform", "U": "lift", "=": "ledge",
	"C": "lantern shrine", "u": "healing spring", "T": "chest", "$": "gem", "*": "diamond ore",
	"s": "Sun Shard ore", "%": "climbing wall", "I": "ice", "F": "secret wall", "<": "one-way wall",
	">": "one-way wall", "K": "key", "D": "castle door"}

var rec: Dictionary                  # the area's record (the runner owns it)
var cave: CaveScene
var seen: Dictionary                 # what the whole run has seen already (letter -> true)
var late := false
var frame := 0
var _snap := {}                      # before the step: where the hero was, what was round it
var _gold := 0
var _stones := 0
var _check := Vector2.ZERO
var _miss_cool := 0
var _iframes := 0                    # the hero's i-frames after the last step (a hit makes them jump up)
var on_event: Callable               # (kind: String, data: Dictionary) for screenshots


static func pair(parent: Node, c: CaveScene, r: Dictionary, seen_so_far: Dictionary, cb: Callable) -> Array:
	var out := []
	for l in [false, true]:
		var w := PlayWatch.new()
		w.cave = c
		w.rec = r
		w.seen = seen_so_far
		w.late = l
		w.on_event = cb
		w.process_physics_priority = 90 if l else -90
		w._gold = Game.gold
		w._stones = Game.stones.size()
		w._check = c.checkpoint
		parent.add_child(w)
		out.append(w)
	out[1].set_meta("twin", out[0])
	return out


func seconds() -> float:
	return frame / 60.0


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(cave) or cave.hero == null or cave.leaving:
		return
	frame += 1
	var h := cave.hero
	if not late:
		_snap = {"pos": h.position, "rect": h.rect(), "hearts": Game.hearts, "cause": _cause(h)}
		if frame % 10 == 1:
			_look()
		return
	var snap: Dictionary = get_meta("twin")._snap
	rec["frames"] = frame
	# Hurt this step: the i-frames jumped up. Not "== IFRAMES - 1": a hit freezes the hero for the
	# hit-stop, so that frame comes ~10 frames later, when the hearts and the place have moved on.
	var hurt := h.iframes > _iframes
	_iframes = h.iframes
	if hurt:
		var cause: String = snap.get("cause", "other")
		rec["hits"].append({"t": snapshot_t(), "cause": cause, "x": snap.pos.x, "y": snap.pos.y})
		if Game.hearts >= Game.max_hearts:              # a hit that leaves every heart: the last one went, you woke at the shrine
			rec["knockouts"].append({"t": snapshot_t(), "cause": cause})
			on_event.call("knockout", {"cause": cause})
		elif rec["hits"].size() == 1:
			on_event.call("first_hit", {"cause": cause})
	elif h.iframes == 0:
		_near_miss(h)
	if Game.gold != _gold or Game.stones.size() != _stones or cave.checkpoint != _check:
		_reward(Game.gold - _gold, Game.stones.size() - _stones, cave.checkpoint != _check)
		_gold = Game.gold
		_stones = Game.stones.size()
		_check = cave.checkpoint


func snapshot_t() -> float:
	return snappedf(seconds(), 0.01)


func _cause(h: HeroSide) -> String:
	if h.position.y > cave.level.height * T + 40.0:
		return "fall"
	if h.rect().end.y > cave.lava_top - 2.0:
		return "rising lava"
	var r := h.rect().grow(4.0)
	for m in cave.monsters.get_children():
		if m is CaveMonster and m.rect().intersects(r):
			return "monster:" + NOVEL.get(m.kind, m.kind)
		elif m is CaveMonster.Arrow and m.rect().intersects(r):
			return "monster:arrow"
	for cell in cave.cells_in(r.grow(2.0)):
		var ch := cave.letter(cell)
		if DANGER.has(ch):
			return DANGER[ch]
	for j in cave.jets:
		if cave.jet_fire(j).intersects(r):
			return "flame jet"
	if h.velocity.y > 300.0:
		return "fall"
	var wide := h.rect().grow(T)                       # the hit came from just out of reach (a lunge, a trap's edge)
	for m in cave.monsters.get_children():
		if m is CaveMonster and m.rect().intersects(wide):
			return "monster:" + NOVEL.get(m.kind, m.kind)
	var near := ""
	for cell in cave.cells_in(wide):
		var ch := cave.letter(cell)
		if DANGER.has(ch):
			return DANGER[ch]
		if ch not in "#. " and ch not in near:
			near += ch
	return "other:" + near


func _near_miss(h: HeroSide) -> void:
	_miss_cool = maxi(0, _miss_cool - 1)
	if _miss_cool > 0:
		return
	var r := h.rect().grow(10.0)
	var close := ""
	for m in cave.monsters.get_children():
		if m is CaveMonster and m.rect().intersects(r):
			close = "monster"
	for cell in cave.cells_in(r):
		var ch := cave.letter(cell)
		if ch in "^~!n" or (ch == "A" and cave.trap_up()):
			close = DANGER[ch]
	for j in cave.jets:
		if cave.jet_on() and cave.jet_fire(j).intersects(r):
			close = "flame jet"
	if close != "":
		rec["near_misses"].append({"t": snapshot_t(), "what": close})
		_miss_cool = 45


func _reward(gold: int, stones: int, shrine: bool) -> void:
	var kind := "gold"
	if stones > 0:
		kind = "Light Stone"
	elif gold == CaveScene.DIAMOND_GOLD:
		kind = "diamond"
	elif gold == CaveScene.CHEST_GOLD:
		kind = "chest"
	elif gold == CaveScene.GEM_GOLD:
		kind = "gem"
	elif gold < 0:
		kind = "lost gold"
	elif shrine and gold == 0:
		kind = "lantern shrine"
	rec["rewards"].append({"t": snapshot_t(), "kind": kind, "gold": gold})
	if kind in ["Light Stone", "diamond", "chest"]:
		on_event.call("reward", {"kind": kind})


## What's on screen now (about 30 × 17 squares round the hero) that this run hasn't shown yet.
func _look() -> void:
	var c := cave.cell_of(cave.hero.position)
	for y in range(c.y - 8, c.y + 9):
		for x in range(c.x - 15, c.x + 16):
			var ch := cave.letter(Vector2i(x, y))
			if NOVEL.has(ch) and not seen.has(ch):
				seen[ch] = true
				rec["new"].append({"t": snapshot_t(), "what": NOVEL[ch]})
	for m in cave.monsters.get_children():
		if m is CaveMonster and not seen.has(m.kind) and m.position.distance_to(cave.hero.position) < 15 * T:
			seen[m.kind] = true
			rec["new"].append({"t": snapshot_t(), "what": NOVEL.get(m.kind, m.kind)})
