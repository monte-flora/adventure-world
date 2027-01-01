class_name VargothPoses
## How Vargoth stands, walks, rushes, tires and falls: a pose for each frame of what he does (GuardianRig has the words).
## The table without a turn is the painting: standing, head low.

const LEGS := ["near_hind", "near_fore", "far_hind", "far_fore"]
const LATE := {"near_hind": 0.0, "near_fore": 0.25, "far_hind": 0.5, "far_fore": 0.75}      # a walk: four beats
const BOUND := {"near_hind": 0.0, "far_hind": 0.08, "near_fore": 0.45, "far_fore": 0.55}   # a rush: hind legs, then forelegs
const UNDER := {"near_hind": 10.0, "near_fore": -13.0, "far_hind": -1.0, "far_fore": -3.0}   # from where a foot is in the painting to under its joint
const STRIDE := 76.0                             # px of ground in a full step of all four...
const LEAP := 190.0                              # ...and in a bound
const TOPPLED := 62.0

const MOUND := {"y": 41.0, "turn": -1.0, "neck": -52.0, "skull": 12.0, "near_fore:x": -20.0, "near_fore:y": 5.0, "near_fore:pitch": -125.0, "far_fore:x": -8.0, "far_fore:y": 5.0, "far_fore:pitch": -125.0,
	"near_hind:x": 34.0, "near_hind:y": 4.0, "near_hind:pitch": -20.0, "far_hind:x": 22.0, "far_hind:y": 0.0, "far_hind:pitch": -20.0}
const HIND_UP := {"y": 25.0, "x": 3.0, "turn": -19.0, "neck": -20.0, "skull": 18.0, "near_fore:x": -26.0, "near_fore:y": 5.0, "near_fore:pitch": -125.0, "far_fore:x": -12.0, "far_fore:y": 4.0, "far_fore:pitch": -125.0}
const KNEEL := {"y": 26.0, "x": 2.0, "turn": -17.0, "neck": -30.0, "skull": 2.0, "near_fore:x": -28.0, "near_fore:y": 5.0, "near_fore:pitch": -125.0, "far_fore:x": -14.0, "far_fore:y": 4.0, "far_fore:pitch": -125.0,
	"near_hind:x": 4.0}
const RISEN := {"y": -1.0, "neck": 16.0, "skull": -8.0}
const LOW := {"y": 4.0, "x": -7.0, "turn": -4.0, "neck": -34.0, "skull": -46.0}
const SPENT := {"y": 9.0, "turn": -5.0, "neck": -66.0, "skull": 14.0, "near_fore:x": 7.0, "far_fore:x": -12.0, "near_hind:x": -5.0, "far_hind:x": 8.0}
const AWAY := {"y": 1.0, "x": -4.0, "turn": 3.0, "neck": 26.0, "skull": 26.0, "near_fore:x": -8.0}
const SWEPT := {"y": 8.0, "x": 6.0, "turn": -8.0, "neck": -58.0, "skull": -34.0, "near_fore:x": 8.0}
const REAR := {"y": -6.0, "x": -6.0, "turn": 15.0, "neck": 6.0, "skull": -20.0, "near_fore:x": 2.0, "near_fore:y": -40.0, "near_fore:pitch": -65.0, "far_fore:x": 4.0, "far_fore:y": -13.0, "far_fore:pitch": -30.0}
const STAMPED := {"y": 5.0, "turn": -6.0, "neck": -28.0, "skull": -6.0, "near_fore:x": 6.0}
const BELLOWS := {"y": 1.0, "x": -3.0, "turn": 5.0, "neck": 30.0, "skull": 44.0}
const REELS := {"y": 3.0, "x": -9.0, "turn": 7.0, "neck": 24.0, "skull": 20.0, "near_fore:x": 4.0, "near_fore:y": -9.0, "near_fore:pitch": -20.0, "far_fore:x": -4.0}
const TREE := {"x": -22.0, "y": -27.0, "turn": 58.0, "neck": -14.0, "skull": -38.0, "near_fore:x": -36.0, "near_fore:y": -66.0, "near_fore:pitch": -60.0, "far_fore:x": -26.0, "far_fore:y": -60.0, "far_fore:pitch": -60.0,
	"near_hind:x": 4.0, "far_hind:x": -8.0}
const FALLEN := {"x": -22.0, "y": -27.0, "turn": 58.0, "neck": -34.0, "skull": -10.0, "near_fore:x": 2.0, "near_fore:y": -88.0, "near_fore:pitch": -100.0, "far_fore:x": -18.0, "far_fore:y": -84.0, "far_fore:pitch": -100.0,
	"near_hind:x": 4.0, "far_hind:x": -8.0}


## [name, pose, frames to come into it] for what the guardian does now.
static func of(g: Vargoth) -> Array:
	var t := g.t
	match g.state:
		"mound":
			return ["mound", _breath(MOUND, g, 0.5), 1]
		"rise":
			if t < 40:
				return ["hind up", HIND_UP, 34]
			return ["risen", RISEN, 40]
		"rush_tell":
			return ["paw", _paw(t), 16]
		"rush":
			return ["rush", _gallop(g.gone / g.rig.grow), 5]
		"spent":
			return ["spent", _breath(SPENT, g, 3.2), 9]
		"thorn_tell":
			return ["rear", REAR, 26]
		"thorns":
			return ["stamp", STAMPED, 3] if t < 16 else ["spent", _breath(SPENT, g, 3.2), 14]
		"flinch":
			return ["reel", REELS, 4]
		"turn":
			return ["turn", _step_round(t), 10]
		"home":
			return ["walk", _walk(g.gone / g.rig.grow, 1.0 if g.x > 6.0 and g.x < 16.0 else (0.0 if g.phase < 3 else 0.6)), 8]
		"sweep_tell":
			return ["away", AWAY, 22]
		"sweep":
			return ["swept", SWEPT, Vargoth.SWEEP - 2]
		"sweep_rest":
			return ["swept", _breath(SWEPT, g, 1.0), 6]
		"bellow_tell":
			return ["bellow", BELLOWS, 40]
		"bellow":
			var b := BELLOWS.duplicate()
			b["skull"] += 2.5 * sin(t * 1.3)
			b["neck"] += 1.5 * sin(t * 0.9)
			return ["bellow", b, 40]
		"kneel":
			return ["kneel", _breath(KNEEL, g, 1.6), 50]
		"stand", "fall":
			return ["tree", TREE, 38]
		"fallen":
			return ["fallen", FALLEN, 30]
	return ["rest", _breath(RISEN if g.awake and g.watch > 0 else {}, g, 1.0), 20]


static func _breath(p: Dictionary, g: Vargoth, deep: float) -> Dictionary:
	var out := p.duplicate()
	var s := sin(g.rig.clock * (0.035 + 0.035 * deep))
	out["y"] = out.get("y", 0.0) + 0.7 * deep * s
	out["neck"] = out.get("neck", 0.0) + 1.0 * deep * s
	return out


## The near forehoof scrapes twice, the antlers come down to point at you.
static func _paw(t: int) -> Dictionary:
	var p := LOW.duplicate()
	if t < 48:
		var k := fposmod(t / 24.0, 1.0)
		p["near_fore:x"] = lerpf(-16.0, 10.0, smoothstep(0.0, 0.45, k)) if k < 0.45 else lerpf(10.0, -16.0, smoothstep(0.5, 0.95, k))
		p["near_fore:y"] = -13.0 * sin(k / 0.45 * PI) if k < 0.45 else 0.0
		p["near_fore:pitch"] = -35.0 if k < 0.45 else -12.0
	return p


static func _foot(p: Dictionary, leg: String, k: float, down: float, reach: float, lift: float, fling := 3.0) -> void:
	var x := 0.0
	if k < down:                                  # on the ground: it stays on its spot while he passes over it
		x = lerpf(reach, -reach, k / down)
		p[leg + ":pitch"] = -22.0 * smoothstep(0.7, 1.0, k / down)
		p[leg + ":y"] = -3.0 * smoothstep(0.75, 1.0, k / down)
	else:
		var s := (k - down) / (1.0 - down)
		x = lerpf(-reach, reach, smoothstep(0.0, 1.0, s)) - fling * sin(s * TAU)
		p[leg + ":y"] = -3.0 * (1.0 - s) - lift * sin(s * PI)
		p[leg + ":pitch"] = lerpf(-22.0, 0.0, s) - 34.0 * sin(s * PI)
	p[leg + ":x"] = UNDER[leg] + x


## low: 0 he looks ahead .. 1 his head is down (under the fallen rib, and when he is beaten).
static func _walk(gone: float, low: float) -> Dictionary:
	var k := gone / STRIDE
	var p := {"y": 1.3 + 0.8 * sin(k * TAU * 2.0), "turn": 1.0 * sin(k * TAU * 2.0 + 1.0), "neck": lerpf(-6.0, -44.0, low) + 3.0 * sin(k * TAU * 2.0 + 2.0), "skull": lerpf(-4.0, 8.0, low)}
	for leg in LEGS:
		_foot(p, leg, fposmod(k + LATE[leg], 1.0), 0.64, STRIDE * 0.64 / 2.0, 9.0)
	return p


static func _gallop(gone: float) -> Dictionary:
	var k := gone / LEAP
	var p := {"y": 3.0 - 4.0 * sin(k * TAU), "turn": 5.0 * sin(k * TAU + 1.2), "neck": -36.0 - 4.0 * sin(k * TAU), "skull": -44.0}
	for leg in LEGS:
		_foot(p, leg, fposmod(k + BOUND[leg], 1.0), 0.3, LEAP * 0.3 / 2.0, 17.0, 13.0)
	return p


static func _step_round(t: int) -> Dictionary:
	var p := {"y": 3.0, "neck": -10.0, "skull": 0.0}
	for i in 4:
		var k := clampf((t - i * 5) / 9.0, 0.0, 1.0)
		p[LEGS[i] + ":x"] = UNDER[LEGS[i]]
		p[LEGS[i] + ":y"] = -9.0 * sin(k * PI)
	return p
