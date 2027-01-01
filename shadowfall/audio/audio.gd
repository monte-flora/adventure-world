extends Node
## Music and sound (autoload `Audio`). Owned by B6. Spec: docs/teen/audio/README.md.
##   Audio.play_sfx("jump")          a sound effect (names in audio/sfx.gd)
##   Audio.play_music("cave")        a tune (audio/tunes.gd); each screen picks its own (SCENE_MUSIC)
##   Audio.intensity = 1.0           push the dark stem in by hand (boss phase 2, Nightfall); 0 = off
##   Audio.duck(true)                music down to 30% under dialogue
##   Audio.set_volume("Music", 0.5)  0..1 for "Master", "Music", "SFX"; saved in user://audio.cfg
##   Audio.toggle_mute()
## Every tune plays as one AudioStreamSynchronized with 2 stems, base and dark, started together.
## The dark stem fades in with Game.gloom: dark = smoothstep(0.3, 0.9, gloom). As it does, the base
## stem drops to 75% and the Music bus low-pass closes from 8 kHz to 1.8 kHz. The gains change at
## most 10 times a second, ramped (a full swing takes 2 s). The stems are real sampled instruments,
## audio/music/<tune>_<stem>.ogg (made by audio/render/render_music.py, see CREDITS-audio.md); a tune
## with a stem file missing falls back to the code synth. The SFX are made in code at first use,
## except the big ones (Sfx.RECORDED): sampled instruments in audio/sfx/<name>.ogg (render_sfx.py).

signal played(sound: String)     # every sound effect, as it starts

const Synth := preload("res://audio/synth.gd")
const Tunes := preload("res://audio/tunes.gd")
const Sfx := preload("res://audio/sfx.gd")

const SCENE_MUSIC := {"title": "overworld", "overworld": "overworld", "boss": "boss"}   # a cave picks its own (CaveSound)
const BUSES := ["Music", "SFX"]
const VOLUME_DEFAULTS := {"Master": 1.0, "Music": 0.35, "SFX": 0.8}
const SETTINGS_PATH := "user://audio.cfg"
const UPDATE_EVERY := 0.1        # seconds between gain updates
const RAMP := 0.05               # the most the dark gain moves per update
const BASE_AT_FULL_DARK := 0.75
const CUTOFF_BRIGHT := 8000.0
const CUTOFF_DARK := 1800.0
const CROSSFADE := 0.9
const DUCK := 0.3
const SFX_VOICES := 16
const MUSIC_TRIM := 0.75         # the music sits under the sounds (user, 2026-12-31), whatever volume is saved
const CUTOFF_WATER := 420.0      # his head is under water
const SILENT_DB := -80.0
const MUSIC_DIR := "res://audio/music/"
const SFX_DIR := "res://audio/sfx/"

var track := ""                  # the tune playing now ("" = none)
var intensity := 0.0             # extra darkness from the game, 0..1 (the dark stem follows the larger)
var dark := 0.0                  # the dark stem's gain now, 0..1
var volumes := VOLUME_DEFAULTS.duplicate()
var muted := false
var ducked := false
var muffled := false             # under water: the music comes from far above (CaveSound)

var _streams := {}               # tune -> AudioStreamSynchronized
var _sounds := {}                # sfx name -> AudioStreamWAV
var _music: AudioStreamPlayer    # the tune playing now
var _fading: AudioStreamPlayer   # the one fading out
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _lowpass := AudioEffectLowPassFilter.new()
var _clock := 0.0
var _tweens := {}                # player -> its fade


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	_load_settings()
	_music = _player("Music")
	_fading = _player("Music")
	for i in SFX_VOICES:
		_voices.append(_player("SFX"))
	Scenes.switched.connect(_on_screen)


func _process(delta: float) -> void:
	_clock += delta
	if _clock >= UPDATE_EVERY:
		_clock = 0.0
		update()


## The dark stem's target gain, 0..1.
func dark_target() -> float:
	return maxf(smoothstep(0.3, 0.9, Game.gloom), clampf(intensity, 0.0, 1.0))


## One gain update: moves `dark` a ramp step towards its target (snap = jump there).
func update(snap := false) -> void:
	var want := dark_target()
	dark = want if snap else move_toward(dark, want, RAMP)
	_lowpass.cutoff_hz = CUTOFF_WATER if muffled else lerpf(CUTOFF_BRIGHT, CUTOFF_DARK, dark)
	if _streams.has(track):
		var s: AudioStreamSynchronized = _streams[track]
		s.set_sync_stream_volume(0, _db(lerpf(1.0, BASE_AT_FULL_DARK, dark)))
		if s.stream_count > 1:
			s.set_sync_stream_volume(1, _db(dark))


## Plays a tune (see Tunes.TUNES), crossfading from the one before. The same tune keeps going.
func play_music(tune: String) -> void:
	if tune == track or not has_tune(tune):
		return
	var stream := music_stream(tune)
	track = tune
	update(true)
	_swap_players(CROSSFADE)
	_music.stream = stream
	_music.volume_linear = 0.0
	_music.play()
	_fade(_music, 1.0, CROSSFADE)


## A tune of tunes.gd, or a cave's (one stem, audio/music/<tune>.ogg, made by render/cave_music.py).
static func has_tune(tune: String) -> bool:
	return Tunes.TUNES.has(tune) or ResourceLoader.exists("%s%s.ogg" % [MUSIC_DIR, tune])


func stop_music(fade := 0.4) -> void:
	track = ""
	_swap_players(fade)


## A tune's stream (made on first use): stem 0 = base, stem 1 = dark. The .ogg stems if both are
## there, else the code synth.
func music_stream(tune: String) -> AudioStreamSynchronized:
	if not _streams.has(tune):
		var stems := recorded_stems(tune)
		if stems.is_empty():
			var t := Tunes.make(tune)
			stems = [Synth.to_stream(t["base"], true), Synth.to_stream(t["dark"], true)]
		var s := AudioStreamSynchronized.new()
		s.stream_count = stems.size()
		for i in stems.size():
			s.set_sync_stream(i, stems[i])
		_streams[tune] = s
	return _streams[tune]


## The tune's sampled-instrument stems [base, dark] from audio/music/, looping; [] if one is missing.
static func recorded_stems(tune: String, dir := MUSIC_DIR) -> Array:
	var out := []
	var alone := "%s%s.ogg" % [dir, tune]
	for path: String in ([alone] if ResourceLoader.exists(alone) else ["base", "dark"].map(func(stem): return "%s%s_%s.ogg" % [dir, tune, stem])):
		if not ResourceLoader.exists(path):
			return []
		# A deep copy, not the cached file: Godot leaks the synchronized playback at quit and would
		# report the file "still in use".
		var s: AudioStreamOggVorbis = load(path).duplicate(true)
		s.loop = true
		out.append(s)
	return out


func play_sfx(sound: String, pitch := 1.0, volume := 1.0) -> void:
	var s := sfx_stream(sound)
	if s == null:
		return
	var p := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	p.stream = s
	p.pitch_scale = pitch
	p.volume_linear = volume
	p.play()
	played.emit(sound)


## A cave's bed of air (Sfx.BEDS): a loop for a player of its own.
func bed(sound: String) -> AudioStream:
	if not _sounds.has(sound):
		var s: AudioStreamOggVorbis = load(SFX_DIR + sound + ".ogg").duplicate(true)
		s.loop = true
		_sounds[sound] = s
	return _sounds[sound]


## A sound: the recorded .ogg (Sfx.RECORDED, audio/sfx/) or the code synth (Sfx.NAMES); null if neither.
func sfx_stream(sound: String) -> AudioStream:
	if not _sounds.has(sound):
		if has_recorded_sfx(sound):
			_sounds[sound] = load(SFX_DIR + sound + ".ogg").duplicate(true)      # see recorded_stems
		elif sound in Sfx.NAMES:
			_sounds[sound] = Synth.to_stream(Sfx.make(sound))
		else:
			push_warning("Audio: no sound called " + sound)
			return null
	return _sounds[sound]


## True if `sound` can play: a code-synth sound or a recorded one whose file is there.
static func has_sfx(sound: String) -> bool:
	return sound in Sfx.NAMES or has_recorded_sfx(sound)


static func has_recorded_sfx(sound: String) -> bool:
	return (sound in Sfx.RECORDED or sound in Sfx.CAVE) and ResourceLoader.exists(SFX_DIR + sound + ".ogg")


func duck(on: bool) -> void:
	ducked = on
	_apply_volumes()


func set_volume(bus: String, value: float, save := true) -> void:
	if not volumes.has(bus):
		return
	volumes[bus] = clampf(snappedf(value, 0.1), 0.0, 1.0)
	_apply_volumes()
	if save:
		_save_settings()


func get_volume(bus: String) -> float:
	return volumes.get(bus, 0.0)


func toggle_mute() -> void:
	muted = not muted
	_apply_volumes()
	_save_settings()


func _on_screen(screen: String) -> void:
	if SCENE_MUSIC.has(screen):
		play_music(SCENE_MUSIC[screen])


func _swap_players(fade: float) -> void:
	var old := _music
	_music = _fading
	_fading = old
	if old.playing:
		_fade(old, 0.0, fade)


## Fades a player to `to` (0..1) over `seconds`; at 0 it stops. A new fade replaces the old one.
func _fade(p: AudioStreamPlayer, to: float, seconds: float) -> void:
	var old: Tween = _tweens.get(p)
	if old and old.is_valid():
		old.kill()
	var tw := create_tween()
	tw.tween_property(p, "volume_linear", to, seconds)
	if to <= 0.0:
		tw.tween_callback(p.stop)
	_tweens[p] = tw


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _make_buses() -> void:
	for bus in BUSES:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), _lowpass)
	_lowpass.cutoff_hz = CUTOFF_BRIGHT


func _apply_volumes() -> void:
	for bus in volumes:
		var v: float = volumes[bus]
		if bus == "Music":
			v *= MUSIC_TRIM * (DUCK if ducked else 1.0)
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), _db(v))
	AudioServer.set_bus_mute(0, muted)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for bus in volumes:
			volumes[bus] = clampf(float(cfg.get_value("volume", bus, volumes[bus])), 0.0, 1.0)
		muted = bool(cfg.get_value("volume", "muted", false))
	_apply_volumes()


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	for bus in volumes:
		cfg.set_value("volume", bus, volumes[bus])
	cfg.set_value("volume", "muted", muted)
	cfg.save(SETTINGS_PATH)


static func _db(linear: float) -> float:
	return SILENT_DB if linear <= 0.0001 else maxf(SILENT_DB, linear_to_db(linear))
