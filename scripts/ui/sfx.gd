extends Node
## Sound effects and background music.

var _pool: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _streams := {}

func _ready() -> void:
	for n in ["slide", "place", "shuffle", "turn", "open", "win", "lose"]:
		_streams[n] = load("res://assets/audio/%s.wav" % n)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	var m: AudioStreamWAV = load("res://assets/audio/music.wav")
	m.loop_mode = AudioStreamWAV.LOOP_FORWARD
	m.loop_begin = 0
	m.loop_end = int(m.get_length() * m.mix_rate)
	_music.stream = m
	_music.volume_db = -20
	add_child(_music)
	Loc.changed.connect(_sync)
	_sync()

func _sync() -> void:
	if Loc.music != _music.playing:
		if Loc.music:
			_music.play()
		else:
			_music.stop()

func play(n: String, volume := 0.0, delay := 0.0) -> void:
	if delay > 0:
		await get_tree().create_timer(delay).timeout
	if not Loc.sound:
		return
	for p in _pool:
		if not p.playing:
			p.stream = _streams[n]
			p.volume_db = volume
			p.pitch_scale = randf_range(0.93, 1.07) if n in ["slide", "place"] else 1.0
			p.play()
			return
