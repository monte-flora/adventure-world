class_name GuardianRig
extends Node2D
## A guardian's jointed figure, posed while the game runs. art/guardians/<id>.json says where the parts are in the one
## picture they were cut from: with no joint turned the figure is that picture, and a pose only says how far each joint is
## turned from it. A pose is a flat table: "x" "y" "turn" move the whole trunk; a part's name turns it (degrees, + lifts
## the front); "<leg>:x" ":y" ":pitch" move a foot from where it stands, and the leg's two bones reach for it.
## Units: game pixels, x forward, y down, (0, 0) the floor under his middle. The guardian picks the poses (pose_of).

const DIR := "res://art/guardians/"
const FAR := 1.35                                # the far legs are painted dark: enough light to count them by

var data := {}
var tex: Texture2D
var cave
var parts := {}                                  # name -> {rect, corner, a, b, at: points of the figure, on}
var order: Array = []
var now := {}                                    # the pose shown
var from := {}                                   # the pose we come from...
var mix := 1.0                                   # ...and how far we are out of it
var mix_by := 1.0
var pose := ""
var flip := -1.0
var squeeze := 1.0                               # narrow for a moment while he turns round
var open := 0.0                                  # the second trunk shows over the first
var topple := 0.0                                # degrees the whole figure has fallen forward, about `foot`
var foot := Vector2.ZERO
var at := {}                                     # where every part is now
var clock := 0
var strands := 3                                  # pale roots he still drags
var tint := Color.WHITE
var grow := 1.0                                  # how much bigger than its units it is shown


func setup(who: String, c) -> void:
	cave = c
	data = JSON.parse_string(FileAccess.get_file_as_string(DIR + who + ".json"))
	tex = load(DIR + str(data["image"]))
	order = data["order"]
	grow = data["grow"]
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	material = c.light.painted_material
	for n in order:
		var p: Dictionary = data["parts"][n]
		var r: Array = p["rect"]
		parts[n] = {"rect": Rect2(r[0], r[1], r[2], r[3]), "corner": point(p["corner"]), "a": point(p["a"]), "b": point(p["b"]), "at": point(p["at"]), "on": p["on"]}


## A point of the picture, in the figure's units.
func point(p: Array) -> Vector2:
	return Vector2(data["origin"][0] - p[0], p[1] - data["origin"][1]) / float(data["unit"])


## Shows a pose, coming out of the last one over so many frames.
func show_pose(n: String, want: Dictionary, frames := 8) -> void:
	clock += 1
	if n != pose:
		from = now.duplicate()
		mix = 0.0 if pose != "" else 1.0
		mix_by = 1.0 / maxi(1, frames)
		pose = n
	mix = minf(1.0, mix + mix_by)
	now = blend(from, want, smoothstep(0.0, 1.0, mix))
	_solve()
	queue_redraw()


static func blend(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for n in a:
		out[n] = lerpf(a[n], b.get(n, 0.0), k)
	for n in b:
		if not a.has(n):
			out[n] = lerpf(0.0, b[n], k)
	return out


static func about(p: Vector2, deg: float) -> Transform2D:
	var t := Transform2D(deg_to_rad(-deg), Vector2.ZERO)       # + lifts the front (x is forward, y down)
	return Transform2D(t.x, t.y, p - t.basis_xform(p))


func _solve() -> void:
	at.clear()
	var body := Transform2D(0.0, Vector2(now.get("x", 0.0), now.get("y", 0.0))) * about(parts["trunk"].a, now.get("turn", 0.0))
	var fall := about(foot, -topple)
	body = fall * body
	for n in order:
		var p: Dictionary = parts[n]
		if p.on == "":
			at[n] = body
	for n in order:
		if parts[n].on == "trunk" and n.ends_with("_upper"):
			_leg(n.trim_suffix("_upper"), body, fall)
	for n in ["neck", "skull", "antlers", "shroud"]:
		if parts.has(n):
			at[n] = at[parts[n].on] * about(parts[n].a, now.get(n, 0.0))


## Two bones from the shoulder (or hip) to a foot on the ground. The knee keeps to the side it has in the picture,
## unless the floor is there; no foot goes under the floor when he topples.
func _leg(leg: String, body: Transform2D, fall: Transform2D) -> void:
	var up: Dictionary = parts[leg + "_upper"]
	var low: Dictionary = parts[leg + "_lower"]
	var hoof: Dictionary = parts[leg + "_hoof"]
	var a: Vector2 = body * up.at
	var stand: Vector2 = low.b
	var aim := stand + Vector2(now.get(leg + ":x", 0.0), now.get(leg + ":y", 0.0))
	if topple != 0.0:
		aim = fall * aim
		aim.y = minf(aim.y, stand.y - 3.0 * topple / 60.0)
	var l1: float = up.a.distance_to(up.b)
	var l2: float = low.a.distance_to(low.b)
	var to := aim - a
	var d := clampf(to.length(), absf(l1 - l2) + 0.1, l1 + l2 - 0.05)
	var side := 1.0 if leg.ends_with("fore") else -1.0          # a foreleg's knee points forward, a hock back
	var bend := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var way := to.angle() - side * bend
	var knee := a + Vector2.from_angle(way) * l1
	if topple != 0.0 and knee.y > stand.y:
		way = to.angle() + side * bend
		knee = a + Vector2.from_angle(way) * l1
	var ankle := a + to.normalized() * d
	at[leg + "_upper"] = _lay(up, a, way - (up.b - up.a).angle())
	at[leg + "_lower"] = _lay(low, knee, (ankle - knee).angle() - (low.b - low.a).angle())
	at[leg + "_hoof"] = _lay(hoof, ankle, deg_to_rad(topple - now.get(leg + ":pitch", 0.0)))


func _lay(p: Dictionary, where: Vector2, turn: float) -> Transform2D:
	var t := Transform2D(turn, Vector2.ZERO)
	return Transform2D(t.x, t.y, where - t.basis_xform(p.a))


## A point of the picture where it is now, in the figure's units (not flipped).
func now_at(part: String, p: Vector2) -> Vector2:
	return at[part] * p


## ...and as it is drawn: from his place on the floor.
func shown(part: String, p: Vector2) -> Vector2:
	var q := now_at(part, p)
	return Vector2(q.x * flip * squeeze, q.y) * grow


func _frame() -> Transform2D:
	return Transform2D(Vector2(flip * squeeze * grow, 0), Vector2(0, grow), Vector2.ZERO)


func _draw() -> void:
	if at.is_empty():
		return
	for n in order:
		var col := tint
		if n == "trunk_open":
			if open > 0.0:
				draw_part(self, n, Color(tint, tint.a * open))
			draw_set_transform_matrix(Transform2D.IDENTITY)
			cave.guardian.draw_on(self)                  # what he wears on his trunk: roots, the Stone's glow
			continue
		if n.begins_with("far_"):
			col = Color(col.r * FAR, col.g * FAR, col.b * FAR, col.a)
		draw_part(self, n, col)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func draw_part(ci: CanvasItem, n: String, col: Color, base := Transform2D.IDENTITY) -> void:
	var p: Dictionary = parts[n]
	var k := 1.0 / float(data["fine"])
	var local := Transform2D(Vector2(-k, 0), Vector2(0, k), p.corner + Vector2(k, -k))      # the picture faces left; one pixel of margin
	ci.draw_set_transform_matrix(base * _frame() * at[n] * local)
	ci.draw_texture_rect_region(tex, Rect2(Vector2.ZERO, p.rect.size), p.rect, col)
