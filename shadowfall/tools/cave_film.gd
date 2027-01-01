extends Node
## Films a cave: still shots of named places, or the robot's whole walk-through (for judging the art).
##   godot --path shadowfall --audio-driver Dummy res://tools/cave_film.tscn -- --file=caves/01_the_easy_moss_cave.txt \
##       --out=/abs/dir --shots=start:3,25;hearth:44,19      a PNG per place (the Hero stands in that square)
##   godot --path shadowfall --audio-driver Dummy --fixed-fps 30 --write-movie /abs/walk.avi res://tools/cave_film.tscn -- \
##       --file=caves/01_the_easy_moss_cave.txt --walk         the robot plays it; then ffmpeg makes the mp4
##   ... -- --file=v3/01_the_taproot.txt --out=/abs/dir --beats="mantle:hero.mantle_t == 7;dam:dams[0].t > 25"
##       the robot plays it, and each picture is taken the first time its words are true (they see the cave's own names)
## --calm: the robot stops to think between moves, for a film a person can follow. --quiet: no foes.
## --watch=38,18,400;43,7,300   the Hero waits at each square for so many frames (he strikes back after the half), to film the foes
## --frames=/abs/dir   with --walk: a picture (f00001.jpg, ...) of every second step, 30 a second, for ffmpeg
## --gloom=0..3 sets the gloom stage. --flat hides the layers (the flat painting, as a cave without scene.json).

func physics_frames(n: int) -> void:                 # the robot asks its "test case" for this
	for i in n:
		await get_tree().physics_frame


func _ready() -> void:
	var a := Paths.cmdline()
	if a.has("gloom"):
		Game.gloom = float(a["gloom"]) / 3.0
	if a.has("flat"):
		CaveArt.polish_root = str(a["flat"])
	Scenes.host = self
	if a.has("walk"):
		if not a.has("calm"):                         # a calm film shows the hearts a player has
			Game.hearts = 99
			Game.max_hearts = 99
	Scenes.goto("cave", {"file": str(a.get("file", CaveScene.DEFAULT_FILE)), "foes": not a.has("quiet")})
	await physics_frames(3)
	var cave: CaveScene = Scenes.screen
	if a.has("watch"):
		Game.max_hearts = 99
		Game.hearts = 99
		for w in str(a["watch"]).split(";"):
			await _watch(cave, w.split(","))
		get_tree().quit()
		return
	if a.has("beats"):
		_beats(cave, str(a["beats"]).split(";"), str(a.get("out", "/tmp")))
	if a.has("frames"):
		_frames_of(str(a["frames"]))
	if a.has("walk") or a.has("beats"):
		var bot := CalmRobot.new(cave, KidHands.new("pro", 1))
		bot.pause = int(str(a["calm"])) if a.has("calm") and a["calm"] is String else (24 if a.has("calm") else 0)
		await bot.run(self, 600)
		await physics_frames(20)
	else:
		for shot in str(a.get("shots", "start:%d,%d" % [cave.level.start().x, cave.level.start().y])).split(";"):
			var cell := shot.get_slice(":", 1).split(",")
			cave.hero.position = cave._cell_spot(Vector2i(int(cell[0]), int(cell[1])))
			cave.hero.velocity = Vector2.ZERO
			cave.cam.reset_smoothing()
			await physics_frames(50)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(str(a.get("out", "/tmp")).path_join(shot.get_slice(":", 0) + ".png"))
	get_tree().quit()


func _watch(cave: CaveScene, w: PackedStringArray) -> void:
	var h := cave.hero
	h.set_meta("test", true)                             # it stands where it is put: no keys
	h.position = cave._cell_spot(Vector2i(int(w[0]), int(w[1])))
	h.velocity = Vector2.ZERO
	cave.cam.reset_smoothing()
	for i in int(w[2]):
		for m in cave.monsters.get_children():
			var to: Vector2 = m.position - h.position
			if i > int(w[2]) / 2 and i % 28 == 0 and absf(to.x) < 74.0 and absf(to.y) < 60.0:
				h.facing = 1 if to.x > 0.0 else -1
				h.attack_pressed = true
		await get_tree().physics_frame


func _frames_of(dir: String) -> void:
	var n := 0
	while true:
		await physics_frames(2)
		await RenderingServer.frame_post_draw
		n += 1
		get_viewport().get_texture().get_image().save_jpg(dir.path_join("f%05d.jpg" % n), 0.9)


func _beats(cave: CaveScene, beats: PackedStringArray, out: String) -> void:
	var left := {}
	for b in beats:
		var e := Expression.new()
		if e.parse(b.get_slice(":", 1)) == OK:
			left[b.get_slice(":", 0)] = e
	while is_instance_valid(cave) and not cave.leaving and not left.is_empty():
		for n in left.keys():
			if left[n].execute([], cave, false) == true:
				left.erase(n)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
				break
		await get_tree().physics_frame
	print("not seen: ", left.keys())


## The robot for a film: it looks around before each new kind of move.
class CalmRobot extends PlayRobot:
	var pause := 0
	var _was := ""

	func do_move(kind: String, t: Vector2i) -> void:
		if pause > 0 and kind != _was and h.state == HeroSide.NORMAL and _l(here() + Vector2i.DOWN) != "-":
			h.ix = 0.0
			await _frames(pause)
			if _done():
				return
		_was = kind
		await super(kind, t)
