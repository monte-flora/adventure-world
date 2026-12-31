class_name V3Props
## The moving things of a `format: 3` cave: sagging brackets, loose stalactites, floating logs, hanging roots.
## They move and count; v3_look.gd draws them all.

const T := 32.0


## One-way top, `width` px wide. The Hero sinks and rises with it.
class Shelf extends AnimatableBody2D:
	var width := 64.0

	func shape_it(w: float) -> void:
		width = w
		sync_to_physics = false
		collision_layer = 1
		var s := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(w, 8)
		s.shape = r
		s.position = Vector2(w / 2.0, 4)
		s.one_way_collision = true
		add_child(s)

	func holds(h: HeroSide) -> bool:
		var feet := h.position.y + h.size.y / 2.0
		return h.is_on_floor() and absf(feet - position.y) < 5.0 \
			and h.position.x + h.size.x / 2.0 > position.x and h.position.x - h.size.x / 2.0 < position.x + width


## A run of `-`: a fungus bracket. Loaded it sags for SAG frames, then tips you off; after a while it is back.
class Bracket extends Shelf:
	const SAG := 54
	const DROP := 6.0                              # px it sinks before it goes
	const GONE := 180
	const BACK := 30                               # springs back over this many frames
	var cave
	var cells: Array[Vector2i] = []
	var load_t := 0.0
	var gone_t := 0
	var off_t := 4
	var home := Vector2.ZERO

	func setup(c, run: Array[Vector2i]) -> void:
		cave = c
		cells = run
		home = Vector2(run[0]) * T
		position = home
		shape_it(run.size() * T)

	func up() -> bool:
		return gone_t == 0

	## 0 level .. 1 about to tip
	func sag() -> float:
		return load_t / SAG

	func tick() -> void:
		if gone_t > 0:
			gone_t -= 1
			if gone_t == 0:
				if Rect2(home, Vector2(width, 8)).grow(2.0).intersects(cave.hero.rect()):
					gone_t = 1                         # not into the Hero
					return
				load_t = 0.0
				position = home
				_letters("-")
			return
		var was := load_t
		off_t = 0 if holds(cave.hero) else off_t + 1
		if off_t < 4:                                 # a frame off its top while it sinks still counts
			load_t += 1.0
		else:
			load_t = maxf(0.0, load_t - 1.0)
		if was == 0.0 and load_t > 0.0:
			cave.creak(home + Vector2(width / 2.0, 4))
		position.y = home.y + DROP * sag()
		if load_t >= SAG:
			tip()

	func tip() -> void:
		gone_t = GONE                                 # it stays sagged, or it would throw you up
		_letters(".")
		cave.creak(home + Vector2(width / 2.0, 4), 10)

	func _letters(ch: String) -> void:
		for c in cells:
			cave.set_letter(c, ch)
		get_child(0).set_deferred("disabled", ch == ".")


## `LL`: a fallen trunk. It lies on the bed, or floats with its top a little over the water.
class Log extends Shelf:
	const THICK := 20.0
	const FLOAT := 8.0                             # px over the surface
	const DIP := 6.0
	const SPEED := 2.0                             # px a frame
	var cave
	var bed := 0.0                                 # its top when it lies on the bed
	var dip := 0.0

	func setup(c, cell: Vector2i, wide: int) -> void:
		cave = c
		shape_it(wide * T)
		bed = (cell.y + 1) * T - THICK
		position = Vector2(cell.x * T, bed)

	func afloat() -> bool:
		return position.y < bed - 1.0

	func tick() -> void:
		dip = move_toward(dip, DIP if holds(cave.hero) else 0.0, 0.6)
		var top: float = cave.surface(Vector2(position.x + width / 2.0, bed))
		var want := minf(bed, top - FLOAT + dip) if top < INF else bed
		var by := clampf(want - position.y, -SPEED, SPEED)
		if by < 0.0 and holds(cave.hero):
			cave.hero.position.y += by                # lift the Hero with it
		position.y += by


## `!`: a loose stalactite. The Hero under it, a sword or a loud sound: it ticks, falls, and its stub stays.
class Stone extends Node2D:
	const SIZE := Vector2(16, 28)
	const WARN := 40
	const HEAVY := 1.3                             # times the Hero's gravity
	const CAP := 18.0 * T
	const UNDER := 24.0                            # px either side of its column that set it off
	var cave
	var cell := Vector2i.ZERO
	var warn := 0
	var falling := false
	var speed := 0.0

	func setup(c, at: Vector2i) -> void:
		cave = c
		cell = at
		position = Vector2(at.x * T + T / 2.0, at.y * T + SIZE.y / 2.0)

	func rect() -> Rect2:
		return Rect2(position - SIZE / 2.0, SIZE)

	func loose() -> void:
		if warn == 0 and not falling:
			warn = 1

	func _hero_under() -> bool:
		var h: HeroSide = cave.hero
		if h.state == HeroSide.DASH or absf(h.position.x - position.x) > UNDER or h.position.y < position.y:
			return false
		for y in range(cell.y + 1, cave.cell_of(h.position).y + 1):
			if cave.solid(cave.letter(Vector2i(cell.x, y))):
				return false
		return true

	func tick() -> void:
		if not falling:
			if warn == 0:
				if _hero_under():
					loose()
				return
			warn += 1
			if warn > WARN:
				falling = true
				cave.set_letter(cell, ".")
			return
		speed = minf(CAP, speed + HeroSide.FEEL_3.gravity * HEAVY / 60.0)
		var bottom := position.y + SIZE.y / 2.0
		var below: Vector2i = cave.cell_of(Vector2(position.x, bottom + speed / 60.0))
		position.y += speed / 60.0
		if rect().intersects(cave.hero.rect()):
			cave.hurt_hero(position, 1)
		for m in cave.monsters.get_children():
			if m is CaveMonster and rect().grow(6.0).intersects(m.rect()) and not m.has_meta("stoned"):
				m.set_meta("stoned", true)
				cave.juice.hit(m, m.hit(position, 3))
		if cave.solid(cave.letter(below)):
			cave.stone_landed(self, below + Vector2i.UP)


## `R`: a hanging root. As the old swinging vine, and it gives under your weight, and you can climb along it.
class Root extends CaveProps.Rope:
	const GIVE := 8.0
	const ALONG := 2.5 * 32.0
	const HANDS := 68.0                            # his fists are this far over his middle: they stay on the root
	var give := 0.0
	var base := 0.0

	func grab(h: Node2D) -> void:
		super(h)
		base = maxf(grip, HANDS)

	func _physics_process(dt: float) -> void:
		give = move_toward(give, GIVE if hero else 0.0, GIVE / 10.0)
		if hero and is_instance_valid(hero):
			base = clampf(base + hero.iy * ALONG * dt, HANDS, length)
			grip = base + give
		super(dt)

	func _draw() -> void:
		pass                                          # v3_look.gd
