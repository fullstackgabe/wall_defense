class_name Hud
extends CanvasLayer

## Painel fixo no canto superior esquerdo com ouro e vidas.
## Atualiza sozinho pelos sinais do GameState.

var _gold_label:  Label
var _lives_label: Label
var _wave_label:  Label
var _total_waves := 3
var _towers_label: Label
var _tower_count: Callable   ## devolve o nº de torres construídas
var _tower_max := 4
var _shown_towers := -1

var sword_power: Control   ## sword_power.gd

# ---------------------------------------------------------------------------

func _ready() -> void:
	_build_ui()
	GameState.gold_changed.connect(_on_gold_changed)
	GameState.lives_changed.connect(_on_lives_changed)
	_on_gold_changed(GameState.gold)
	_on_lives_changed(GameState.lives)

func _build_ui() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	panel.add_theme_stylebox_override("panel",
		Styles.bordered(Color(Styles.NIGHT, 0.85), Styles.GOLD, 8, 2))
	add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 20)
	panel.add_child(hbox)

	_gold_label  = _make_label(Styles.GOLD)
	_lives_label = _make_label(Styles.SNOW)
	hbox.add_child(_gold_label)
	hbox.add_child(_lives_label)
	_wave_label = _make_label(Styles.ICE)
	hbox.add_child(_wave_label)
	_towers_label = _make_label(Styles.SNOW)
	hbox.add_child(_towers_label)
	_wave_label.text = "Onda: 1/%d" % _total_waves

	## Poder: espada de fogo do Jon (canto inferior direito), carrega matando inimigos
	sword_power = preload("res://sword_power.gd").new()
	add_child(sword_power)

func _make_label(color: Color) -> Label:
	var lbl := Label.new()
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", 16)
	return lbl

# ---------------------------------------------------------------------------

func _on_gold_changed(value: int) -> void:
	_gold_label.text = "Ouro: %d" % value


func set_total_waves(n: int) -> void:
	_total_waves = n
	_wave_label.text = "Onda: 1/%d" % n

## Contador "Torres: N/4" (atualiza sozinho: construir, vender e o dragão mudam o número).
func set_tower_source(count: Callable, max_towers: int) -> void:
	_tower_count = count
	_tower_max = max_towers

func _process(_delta: float) -> void:
	if not _tower_count.is_valid():
		return
	var n: int = _tower_count.call()
	if n != _shown_towers:
		_shown_towers = n
		_towers_label.text = "Torres: %d/%d" % [n, _tower_max]
		_towers_label.add_theme_color_override("font_color", Styles.GOLD if n >= _tower_max else Styles.SNOW)

func set_wave(n: int) -> void:
	_wave_label.text = "Onda: %d/%d" % [maxi(n, 1), _total_waves]

func _on_lives_changed(value: int) -> void:
	_lives_label.text = "Vidas: %d" % value
	if value <= 3:
		_lives_label.add_theme_color_override("font_color", Styles.BLOOD.lightened(0.3))
