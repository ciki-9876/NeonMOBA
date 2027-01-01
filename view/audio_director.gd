extends Node
## Presentation only. The simulation never reads the mix, clocks or random stream.
const CAPACITY := 22
const C = preload("res://game/consts.gd")
var themes: Array[AudioStream] = []
const IMPORTANT := ["warning", "ui_ult", "ui_lock", "ui_ban", "ui_slam", "boss"]
var pool: Array[AudioStreamPlayer] = []
var decks: Array[AudioStreamPlayer] = []
var ambient: AudioStreamPlayer
var current := -1
var song: AudioStream
var previewing := false
var _resume_song: AudioStream
var _resume_at := 0.0
var _transition: Tween
var _next := {}
var _last := {}
var _rng := RandomNumberGenerator.new()
var _serial := 0

func _ready() -> void:
	for letter in ["a", "b", "c"]:
		themes.append(load("res://sfx/live/theme_%s.ogg" % letter))
	for channel in ["Music"] + GameSettings.CHANNELS:
		if AudioServer.get_bus_index(channel) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, channel)
	# The bus layout lives longer than the scene. Never stack limiters on reload.
	var limited := false
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			limited = true
	if not limited:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limiter)
	GameSettings.apply_audio()
	for i in CAPACITY:
		pool.append(_player("Combat"))
	for i in 2:
		decks.append(_player("Music"))
	ambient = _player("Ambient")
	play_music(themes[0], 0.0)

## Settings and codex share SELECT with career and draft. Only change
## the music when the actual context changes, not on every page refresh.
func follow_scene(state: int, career: bool, series: bool, arena: bool, story: bool) -> void:
	if previewing:
		return
	var next: AudioStream = themes[0]
	if state == C.S.PLAY or state == C.S.END:
		next = themes[2]
	elif story:
		next = null
	elif state == C.S.SELECT:
		if arena or (career and series):
			next = themes[2]
		elif career:
			next = themes[1]
	if next != song:
		play_music(next, 0.8)

func _player(channel: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = channel
	add_child(player)
	return player

## Native sample-accurate loops. Keep the imported resources unchanged.
static func looped(source: AudioStream) -> AudioStream:
	var copy := source.duplicate() as AudioStream
	if copy is AudioStreamWAV:
		copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
		copy.loop_end = roundi(copy.get_length() * copy.mix_rate)
	elif copy is AudioStreamOggVorbis or copy is AudioStreamMP3:
		copy.loop = true
	return copy

func play_music(source: AudioStream, seconds := 0.4, offset := 0.0) -> void:
	if source == song and (source == null or decks[current].playing):
		return
	if _transition != null:
		_transition.kill()
	song = source
	var previous := current
	current = -1
	if source != null:
		# A new selection can arrive while the previous song is still fading out.
		current = 1 if previous == 0 or (previous < 0 and decks[0].volume_linear > decks[1].volume_linear) else 0
	if seconds > 0:
		_transition = create_tween().set_parallel().set_ignore_time_scale(true)
	for i in decks.size():
		var p := decks[i]
		var gain := 0.0
		if i == current:
			p.stop()
			p.stream = looped(source)
			p.volume_linear = 0.0
			p.play(offset)
			gain = db_to_linear(GameSettings.MUSIC_BASE_DB)
		elif not p.playing:
			continue
		if seconds > 0:
			_transition.tween_property(p, "volume_linear", gain, seconds)
		else:
			p.volume_linear = gain
	if seconds > 0:
		_transition.finished.connect(_silence_old)
	else:
		_silence_old()

func _silence_old() -> void:
	for i in decks.size():
		if i != current:
			decks[i].stop()
			decks[i].stream = null

func play_effect(key: String, sources: Array, pitch := 1.0, gain := 0.0, gap := 0.0, channel := "") -> bool:
	if sources.is_empty():
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if now < float(_next.get(key, 0.0)):
		return false
	var priority := 2 if key in IMPORTANT else (0 if key == "ui_hover" else 1)
	var p := _available(priority)
	if p == null:
		return false
	var index := _rng.randi_range(0, sources.size() - 1)
	if sources.size() > 1 and _last.get(key, -1) == index:
		index = (index + 1) % sources.size()
	if sources[index] == null:
		return false
	_last[key] = index
	_next[key] = now + maxf(gap, 0.045 if key == "ui_hover" else 0.0)
	_serial += 1
	p.stop()
	p.bus = channel if channel != "" else ("UI" if key.begins_with("ui_") or key in ["select", "deny"] else "Combat")
	p.set_meta("priority", priority)
	p.set_meta("serial", _serial)
	p.stream = sources[index]
	p.pitch_scale = pitch
	p.volume_db = gain
	p.play()
	return true

func _available(priority: int) -> AudioStreamPlayer:
	var oldest: AudioStreamPlayer
	var order := _serial + 1
	for p in pool:
		if not p.playing:
			return p
		var rank := int(p.get_meta("priority"))
		var age := int(p.get_meta("serial"))
		if rank < priority or (rank == priority and age < order):
			oldest = p
			priority = rank
			order = age
	return oldest

func stop_effects() -> void:
	for p in pool:
		p.stop()
	_next.clear()

func begin_preview() -> void:
	if previewing:
		return
	previewing = true
	_resume_song = song
	_resume_at = decks[current].get_playback_position() if current >= 0 else 0.0
	stop_effects()
	play_music(null, 0.15)

func end_preview() -> void:
	if not previewing:
		return
	previewing = false
	ambient.stop()
	ambient.stream = null
	stop_effects()
	if _resume_song != null and song == _resume_song:
		# The user auditioned the original track too.
		decks[current].seek(_resume_at)
	else:
		play_music(_resume_song, 0.25, _resume_at)
	_resume_song = null
