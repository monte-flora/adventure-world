extends SceneTree
## Screenshots of the opening movie (a silent window): 3 moments of each scene, to look at and judge.
##   godot --path shadowfall --audio-driver Dummy --fixed-fps 60 -s ui/intro/shots.gd -- --out=/abs/dir [--at=1.5,5,8.5]
## Saves <dir>/<scene number>_<scene>_<seconds>.png. With --film=/abs/dir it also saves every 4th frame
## there as f00001.jpg... (15 a second): ffmpeg -framerate 15 -i f%05d.jpg -pix_fmt yuv420p intro.mp4
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var opts := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var out: String = opts.get("out", "/tmp/intro")
	DirAccess.make_dir_recursive_absolute(out)
	var times: PackedFloat64Array = []
	for t in str(opts.get("at", "1.5,5,8.5")).split(","):
		times.append(float(t))
	await process_frame
	root.get_node("Scenes").goto("title")
	for i in 5:
		await process_frame
	var title = current_scene
	title.choose("New journey")
	var movie = title.movie
	var film: String = opts.get("film", "")
	if film != "":
		DirAccess.make_dir_recursive_absolute(film)
	var shot := 0
	while title.movie != null:
		var frame := 0
		for t in times:
			while frame < int(t * 60):
				await process_frame
				frame += 1
				if film != "" and frame % 4 == 0:
					await RenderingServer.frame_post_draw
					shot += 1
					root.get_texture().get_image().save_jpg("%s/f%05d.jpg" % [film, shot], 0.85)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%d_%s_%04.1f.png" % [out, movie.index + 1, movie.key, t])
		if movie.index == movie.cards.size() - 1:
			break
		title.press("jump")
	quit()
