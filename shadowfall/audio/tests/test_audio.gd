extends TestCase
## Audio: the stems follow the gloom, the recorded stems loop in step, the synth fallback works, it all fits.

const Synth := preload("res://audio/synth.gd")
const Tunes := preload("res://audio/tunes.gd")
const Sfx := preload("res://audio/sfx.gd")


func test_buses() -> void:
	for bus in ["Master", "Music", "SFX"]:
		check(AudioServer.get_bus_index(bus) != -1, "bus " + bus)
	check_eq(AudioServer.get_bus_send(AudioServer.get_bus_index("Music")), &"Master", "Music goes to Master")


func test_stems_switch_with_gloom() -> void:
	Audio.play_music("overworld")
	var s: AudioStreamSynchronized = Audio.music_stream("overworld")
	Audio.update(true)
	check_eq(Audio.dark, 0.0, "bright world: no dark stem")
	check(s.get_sync_stream_volume(1) <= Audio.SILENT_DB, "dark stem silent at gloom 0")
	check(is_equal_approx(s.get_sync_stream_volume(0), 0.0), "base stem full at gloom 0")
	Game.gloom_limit = 1.0                # the full teen dark
	Game.tick(Game.GLOOM_MINUTES * 60.0)  # all the way dark
	check_eq(Game.gloom, 1.0, "gloom reached 1")
	Audio.update()
	check(Audio.dark > 0.0 and Audio.dark < 1.0, "the dark stem ramps in, not a jump")
	for i in 30:
		Audio.update()
	check_eq(Audio.dark, 1.0, "full dark after the ramp")
	check(is_equal_approx(s.get_sync_stream_volume(1), 0.0), "dark stem at full volume")
	check(s.get_sync_stream_volume(0) < -1.0, "base stem drops under the dark")
	Game.take_stone("dawn")  # pushes the gloom back to 0.75
	Audio.update(true)
	check(Audio.dark > 0.5 and Audio.dark < 1.0, "a Light Stone pulls the dark stem back")
	Game.reset()
	Audio.intensity = 1.0
	Audio.update(true)
	check_eq(Audio.dark, 1.0, "intensity pushes the dark stem in by hand")
	Audio.intensity = 0.0
	Audio.update(true)


func test_each_screen_picks_its_tune() -> void:
	for screen in Audio.SCENE_MUSIC:
		Scenes.goto(screen)
		await frames(1)
		check_eq(Audio.track, Audio.SCENE_MUSIC[screen], screen + " plays its tune")
		check(Audio._music.playing, screen + ": the music player runs")


## The music is sampled instruments: both stems of every tune are .ogg files, the same length,
## exactly 8 bars, looping from the start (so they stay in step in the AudioStreamSynchronized).
func test_recorded_stems_loop_in_step() -> void:
	var bytes := 0
	for tune in Tunes.TUNES:
		var s: AudioStreamSynchronized = Audio.music_stream(tune)
		var bar := Tunes.step_of(tune) * Tunes.STEPS_PER_BAR
		for i in 2:
			var stem = s.get_sync_stream(i)
			check(stem is AudioStreamOggVorbis, "%s stem %d is a recorded .ogg" % [tune, i])
			if not stem is AudioStreamOggVorbis:
				continue
			check(stem.loop and stem.loop_offset == 0.0, "%s stem %d loops from the start" % [tune, i])
			check(absf(stem.get_length() - 8 * bar) < 0.001, "%s stem %d: %.4f s = 8 bars" % [tune, i, stem.get_length()])
		check(is_equal_approx(s.get_sync_stream(0).get_length(), s.get_sync_stream(1).get_length()),
			tune + ": stems the same length")
		for stem in ["base", "dark"]:
			bytes += FileAccess.get_file_as_bytes("%s%s_%s.ogg" % [Audio.MUSIC_DIR, tune, stem]).size()
	check(bytes > 0 and bytes < 8 * 1024 * 1024, "music files %d KB, under 8 MB" % (bytes / 1024))


## A missing stem file: the tune falls back to the code synth, which also loops on whole bars.
func test_synth_fallback_loops_on_whole_bars() -> void:
	for tune in Tunes.TUNES:
		check(Audio.recorded_stems(tune, "res://no_such_dir/").is_empty(), tune + ": no files, no stems")
		var t := Tunes.make(tune)
		var base := Synth.to_stream(t["base"], true)
		var dark := Synth.to_stream(t["dark"], true)
		check_eq(base.data.size(), dark.data.size(), tune + ": synth stems the same length")
		check_eq(base.loop_mode, AudioStreamWAV.LOOP_FORWARD, tune + ": base loops")
		var bar := int(Synth.RATE * Tunes.step_of(tune)) * Tunes.STEPS_PER_BAR
		check_eq(base.loop_end % bar, 0, tune + ": whole bars")
		check(base.loop_end / bar >= 4, tune + ": at least 4 bars")


## The tunes aren't steady eighths: every lead mixes note lengths and rests, every beat varies its bars.
func test_tunes_have_varied_rhythm() -> void:
	for tune in Tunes.TUNES:
		var parts := Tunes.parts(tune)
		for part in parts:
			check_eq(Synth.tokens(parts[part]).size(), 8 * Tunes.STEPS_PER_BAR, "%s %s: 8 whole bars" % [tune, part])
		for part in ["lead", "dark_lead"]:
			var seq := Synth.tokens(parts[part])
			var lengths := {}
			var i := 0
			while i < seq.size():
				var hold := 1
				while i + hold < seq.size() and seq[i + hold] == "-":
					hold += 1
				if seq[i] != "." and seq[i] != "-":
					lengths[hold] = true
				i += hold
			check(lengths.size() >= 3, "%s %s: %d note lengths, want 3+" % [tune, part, lengths.size()])
			check("." in seq, "%s %s: has rests" % [tune, part])
		var bars := {}
		var beat := Synth.tokens(parts.beat)
		for b in 8:
			bars[" ".join(beat.slice(b * Tunes.STEPS_PER_BAR, (b + 1) * Tunes.STEPS_PER_BAR))] = true
		check(bars.size() >= 3, "%s beat: %d different bars, want 3+" % [tune, bars.size()])


func test_peaks_and_size_budget() -> void:
	var music_bytes := 0
	for tune in Tunes.TUNES:
		var t := Tunes.make(tune)
		for stem in ["base", "dark"]:
			var p := Synth.peak(t[stem])
			check(p > 0.1 and p <= 0.9, "%s %s peak %.2f in (0.1, 0.9]" % [tune, stem, p])
			music_bytes += t[stem].size() * 2
	check(music_bytes < 16 * 1024 * 1024, "music in memory under 16 MB")
	var sfx_bytes := 0
	for sound in Sfx.NAMES:
		var w := Audio.sfx_stream(sound)
		check(w != null and w.data.size() > 0, sound + " is made")
		var buf := Sfx.make(sound)
		check(Synth.peak(buf) <= 1.0, sound + " doesn't clip")
		sfx_bytes += w.data.size()
	check(sfx_bytes < 1024 * 1024, "sound effects under 1 MB")


## The big sounds are sampled instruments: every Sfx.RECORDED name has its .ogg, a one-shot under
## 5 s (not looping), and they all fit in 512 KB. A recorded name plays its file, not the synth.
func test_recorded_sfx() -> void:
	var bytes := 0
	for sound in Sfx.RECORDED:
		var path := "%s%s.ogg" % [Audio.SFX_DIR, sound]
		check(ResourceLoader.exists(path), sound + ": file is there")
		check(Audio.has_sfx(sound), sound + ": can play")
		var s = Audio.sfx_stream(sound)
		check(s is AudioStreamOggVorbis, sound + " is a recorded .ogg")
		if s is AudioStreamOggVorbis:
			check(not s.loop, sound + " doesn't loop")
			check(s.get_length() > 0.2 and s.get_length() < 5.0, "%s: %.2f s, a short one-shot" % [sound, s.get_length()])
		check(sound not in Sfx.NAMES, sound + ": not also a synth recipe")
		bytes += FileAccess.get_file_as_bytes(path).size()
	check(bytes > 0 and bytes < 512 * 1024, "recorded sfx %d KB, under 512 KB" % (bytes / 1024))
	check(not Audio.has_sfx("no_such_sound"), "an unknown name can't play")


func test_play_sfx_and_volumes() -> void:
	Audio.play_sfx("jump")
	Audio.play_sfx("no_such_sound")  # a warning, not a crash
	check(Audio._voices.any(func(p): return p.playing and p.stream == Audio.sfx_stream("jump")), "jump plays")
	var was: float = Audio.get_volume("Music")
	Audio.set_volume("Music", 0.53, false)
	check(is_equal_approx(Audio.get_volume("Music"), 0.5), "volumes go in steps of 10%")
	Audio.duck(true)
	var db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	check(is_equal_approx(db, linear_to_db(0.5 * Audio.MUSIC_TRIM * Audio.DUCK)), "duck: music to 30%")
	Audio.duck(false)
	Audio.set_volume("Music", was, false)


func test_freq() -> void:
	check(is_equal_approx(Synth.freq("A4"), 440.0), "A4 is 440 Hz")
	check(is_equal_approx(Synth.freq("A3"), 220.0), "A3 is 220 Hz")
	check(absf(Synth.freq("C4") - 261.63) < 0.01, "C4")
