extends SceneTree
## Screenshots of the opening movie (a silent window), to look at and judge. It lets the movie play by itself.
##   godot --path shadowfall --audio-driver Dummy --fixed-fps 60 -s ui/intro/shots.gd -- --out=/abs/dir [--at=1.5,4,6.5]
## Saves <dir>/<shot number>_<shot>_<seconds>.png at those seconds of every shot. With --film=/abs/dir it
## also saves every 4th frame there as f00001.jpg... (15 a second):
##   ffmpeg -framerate 15 -i f%05d.jpg -vf scale=960:540 -pix_fmt yuv420p intro.mp4
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var opts := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var out: String = opts.get("out", "/tmp/intro")
	DirAccess.make_dir_recursive_absolute(out)
	var film: String = opts.get("film", "")
	if film != "":
		DirAccess.make_dir_recursive_absolute(film)
	var times: Array[float] = []
	for t in str(opts.get("at", "1.5,4,6.5")).split(","):
		times.append(float(t))
	await process_frame
	root.get_node("Scenes").goto("title")
	for i in 5:
		await process_frame
	var title = current_scene
	title.choose("New journey")
	var movie = title.movie
	var frame := 0
	var shot := 0
	var done := {}                       # "<index>_<time>" already saved
	while is_instance_valid(title) and title.movie != null:
		await process_frame
		frame += 1
		if not is_instance_valid(title) or title.movie == null:
			break
		var grab := film != "" and frame % 4 == 0
		for t in times:
			var id := "%d_%s" % [movie.index, t]
			if movie.clock >= t and not done.has(id):
				done[id] = true
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/%d_%s_%04.1f.png" % [out, movie.index + 1, movie.key, t])
		if grab:
			await RenderingServer.frame_post_draw
			shot += 1
			root.get_texture().get_image().save_jpg("%s/f%05d.jpg" % [film, shot], 0.85)
	quit()
