extends Node
## Sound effects and background music.

var _pool: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _streams := {}
var _track := 0
const MUSIC := ["music", "music_old"]

func _ready() -> void:
	for n in ["slide", "place", "shuffle", "turn", "open", "win", "lose"]:
		_streams[n] = load("res://assets/audio/%s.wav" % n)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.finished.connect(func():      # the two pieces alternate
		_track = 1 - _track
		_sync())
	_music.volume_db = -20
	add_child(_music)
	Loc.changed.connect(_sync)
	_sync()

func _sync() -> void:
	if Loc.music != _music.playing:
		if Loc.music:
			_music.stream = load("res://assets/audio/%s.wav" % MUSIC[_track])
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
