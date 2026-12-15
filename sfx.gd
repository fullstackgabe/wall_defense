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
var muted := false
var _mute_btn: Button

const SETTINGS := "user://audio.cfg"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   ## toca com o jogo pausado (modais, game over)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_DB
	add_child(_music)
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		muted = bool(cfg.get_value("audio", "muted", false))
	AudioServer.set_bus_mute(0, muted)
	_build_mute_button()

# --- Botão de som (alto-falante), canto inferior direito, em todas as telas (14/12/2026) ---

func _build_mute_button() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50   ## acima do HUD e das telas de início/fim; abaixo do aviso de girar (100)
	add_child(layer)
	_mute_btn = Button.new()
	_mute_btn.focus_mode = Control.FOCUS_NONE   ## Enter/espaço não alternam o som sem querer
	_mute_btn.custom_minimum_size = Vector2(48, 48)
	_mute_btn.size = Vector2(48, 48)
	_mute_btn.position = Vector2(1280 - 48 - 12, 720 - 48 - 12)
	_mute_btn.tooltip_text = "Som ligado/desligado"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.45)
	sb.set_corner_radius_all(24)
	_mute_btn.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate() as StyleBoxFlat
	sbh.bg_color = Color(0, 0, 0, 0.65)
	_mute_btn.add_theme_stylebox_override("hover", sbh)
	_mute_btn.add_theme_stylebox_override("pressed", sbh)
	_mute_btn.draw.connect(_draw_speaker)
	_mute_btn.pressed.connect(toggle_mute)
	layer.add_child(_mute_btn)

func toggle_mute() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "muted", muted)
	cfg.save(SETTINGS)
	_mute_btn.queue_redraw()
	if not muted:
		play("ui_click")

## Alto-falante desenhado em código (sem depender de fonte com emoji); mudo = X vermelho.
func _draw_speaker() -> void:
	var c := Vector2(24, 24)
	var col := Color(1, 0.95, 0.8)
	_mute_btn.draw_rect(Rect2(c + Vector2(-13, -5), Vector2(7, 10)), col)
	_mute_btn.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -5), c + Vector2(2, -12), c + Vector2(2, 12), c + Vector2(-6, 5)]), col)
	if muted:
		var red := Color(1, 0.35, 0.3)
		_mute_btn.draw_line(c + Vector2(6, -6), c + Vector2(15, 6), red, 3.0)
		_mute_btn.draw_line(c + Vector2(15, -6), c + Vector2(6, 6), red, 3.0)
	else:
		_mute_btn.draw_arc(c + Vector2(2, 0), 7.0, -0.9, 0.9, 12, col, 2.5)
		_mute_btn.draw_arc(c + Vector2(2, 0), 12.0, -0.9, 0.9, 16, col, 2.5)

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
