extends Node
## Films a cave: still shots of named places, or the robot's whole walk-through (for judging the art).
##   godot --path shadowfall --audio-driver Dummy res://tools/cave_film.tscn -- --file=caves/01_the_easy_moss_cave.txt \
##       --out=/abs/dir --shots=start:3,25;hearth:44,19      a PNG per place (the Hero stands in that square)
##   godot --path shadowfall --audio-driver Dummy --fixed-fps 30 --write-movie /abs/walk.avi res://tools/cave_film.tscn -- \
##       --file=caves/01_the_easy_moss_cave.txt --walk         the robot plays it; then ffmpeg makes the mp4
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
		Game.hearts = 99
		Game.max_hearts = 99
	Scenes.goto("cave", {"file": str(a.get("file", CaveScene.DEFAULT_FILE))})
	await physics_frames(3)
	var cave: CaveScene = Scenes.screen
	if a.has("walk"):
		var bot := CaveRobot.new(cave)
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
