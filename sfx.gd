extends Node
## Autoload `Sfx`: efeitos e música. Sons sintetizados (sfx/*.wav, gerados por script, sem direitos de terceiros).
## Sfx.play("nome") toca res://sfx/nome.wav; vários ao mesmo tempo via pool. Limita repetição do mesmo som
## (`MIN_GAP`) para tiro/acerto em massa não estourar.

const POOL_SIZE := 16
const MIN_GAP := 0.05           # s mínimos entre duas vezes o mesmo som
const MUSIC_DB := -14.0

var _players: Array[AudioStreamPlayer] = []
var _cache := {}
var _last := {}
var _next := 0
var _music: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   ## toca com o jogo pausado (modais, game over)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_DB
	add_child(_music)

func _stream(name: String) -> AudioStream:
	if not _cache.has(name):
		var mp3 := "res://sfx/%s.mp3" % name   ## música baixada (MP3) tem prioridade sobre o WAV
		_cache[name] = load(mp3) if ResourceLoader.exists(mp3) else load("res://sfx/%s.wav" % name)
	return _cache[name]

func play(name: String, volume_db := 0.0, pitch_jitter := 0.06) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(name, -1.0)) < MIN_GAP:
		return
	_last[name] = now
	var p := _players[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = _stream(name)
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()

func play_music(name := "music") -> void:
	if _music.playing and _music.stream == _stream(name):
		return
	var s := _stream(name)
	if s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
	elif s is AudioStreamMP3:
		s.loop = true
	_music.stream = s
	_music.play()

func stop_music() -> void:
	_music.stop()
