extends Node2D

## Scene tree expected:
##   Main (this script)
##     Map       (map.gd)
##     TowerMenu (tower_menu.gd, Control)

const _ArcherTower = preload("res://archer_tower.gd")
const _DragonglassTower = preload("res://dragonglass_tower.gd")
const _WildfireTower = preload("res://wildfire_tower.gd")
const _WaveManager = preload("res://wave_manager.gd")
const _JonSnow     = preload("res://jon_snow.gd")
const _Hud         = preload("res://hud.gd")
const Styles       = preload("res://styles.gd")

const TOWER_SCRIPTS := { "archer": _ArcherTower, "dragonglass": _DragonglassTower, "wildfire": _WildfireTower }
const JON_SNOW_SPAWN_CELL := Vector2i(20, 14)
## Câmera afastada: o fundo ilustrado (400×224 ×4 = 1600×896) preenche exatamente a
## tela de 1280×720 (zoom 720/896 ≈ 0.80); o grid jogável ocupa os primeiros 880 px.
const CAMERA_ZOOM := 720.0 / 896.0
const RESPAWN_DELAY := 30.0   ## s até poder ressuscitar o Jon (usuário: 30 s)

@onready var _map:        Node2D  = $Map
@onready var _tower_menu: Control = $TowerMenu

var _wave_manager   = null
var _jon_snow       = null
var _hud = null
var _fire_sword     := false   ## espada de fogo ativa agora (vale também para o Jon ressuscitado)
var _respawning:    bool  = false
var _respawn_timer: float = 0.0
var _respawn_btn:   Button = null
var _respawn_label: Label  = null
var _respawn_canvas: CanvasLayer = null

# ---------------------------------------------------------------------------

func _ready() -> void:
	Sfx.stop_music()   ## música só na tela inicial (usuário 14/12)
	$Camera2D.zoom = Vector2(CAMERA_ZOOM, CAMERA_ZOOM)
	_tower_menu.scale = Vector2.ONE / CAMERA_ZOOM   # menu no mundo, mas do mesmo tamanho na tela
	_wave_manager = _WaveManager.new()
	add_child(_wave_manager)
	_wave_manager.setup(_map, _map)

	_map.pad_clicked.connect(_on_pad_clicked)
	_tower_menu.tower_chosen.connect(_on_tower_chosen)

	GameState.state_changed.connect(_on_state_changed)
	var hud = _Hud.new()
	add_child(hud)
	hud.set_total_waves(_wave_manager.total_waves())
	hud.set_tower_source(_map.tower_count, _tower_menu.MAX_TOWERS)
	_wave_manager.wave_changed.connect(hud.set_wave)
	## espada de fogo: carrega com as mortes, ativa por um tempo ao clicar
	_hud = hud   ## a espada de fogo só carrega com golpes do Jon (ligado em _spawn_jon_snow)
	hud.sword_power.activated.connect(func():
		_fire_sword = true
		if is_instance_valid(_jon_snow):
			_jon_snow.enable_fire_sword())
	hud.sword_power.expired.connect(func():
		_fire_sword = false
		if is_instance_valid(_jon_snow):
			_jon_snow.disable_fire_sword())
	_wave_manager.victory.connect(_show_victory)
	_build_respawn_ui()
	_spawn_jon_snow()
	## a tela de início virou o menu animado (title_screen.tscn, 14/12/2026); _show_start ficou sem uso

# ---------------------------------------------------------------------------

func _spawn_jon_snow() -> void:
	if is_instance_valid(_jon_snow):
		return
	_jon_snow = _JonSnow.new()
	## Linha 14 (logo abaixo do portão), centralizado na estrada do meio (x = 800);
	## o centro da célula 20 ficava 20 px à direita.
	_jon_snow.global_position = Vector2(_JonSnow.HOLE_X_MID, _map.cell_to_world(JON_SNOW_SPAWN_CELL).y)
	_map.add_child(_jon_snow)
	if _hud:
		_jon_snow.hit_landed.connect(_hud.sword_power.on_jon_hit)
	if _fire_sword:
		_jon_snow.enable_fire_sword()
	_respawning = false
	_respawn_canvas.visible = false

func _build_respawn_ui() -> void:
	_respawn_canvas = CanvasLayer.new()
	_respawn_canvas.visible = false
	add_child(_respawn_canvas)

	var cx := 1280 / 2.0

	_respawn_btn = Button.new()
	_respawn_btn.text = "Ressuscitar"
	_respawn_btn.custom_minimum_size = Vector2(200, 46)
	_respawn_btn.position = Vector2(cx - 100, 12)
	_respawn_btn.disabled = true
	_respawn_btn.add_theme_font_size_override("font_size", 14)
	Styles.gold_button(_respawn_btn, Styles.GOLD, Styles.GOLD.lightened(0.2))
	_respawn_btn.add_theme_color_override("font_color", Styles.NIGHT)
	_respawn_btn.pressed.connect(_spawn_jon_snow)
	_respawn_canvas.add_child(_respawn_btn)

	_respawn_label = Label.new()
	_respawn_label.add_theme_color_override("font_color", Styles.SNOW)
	_respawn_label.add_theme_font_size_override("font_size", 14)
	_respawn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_respawn_label.position = Vector2(cx - 100, 64)
	_respawn_label.custom_minimum_size = Vector2(200, 24)
	_respawn_canvas.add_child(_respawn_label)

func _process(delta: float) -> void:
	if not _respawning:
		if not is_instance_valid(_jon_snow) and not _respawn_canvas.visible:
			_respawning = true
			_respawn_timer = RESPAWN_DELAY
			_respawn_canvas.visible = true
			_respawn_label.visible = true
			_respawn_btn.disabled = true
		return

	_respawn_timer -= delta
	if _respawn_timer > 0.0:
		_respawn_label.text = "Aguarde %ds" % ceili(_respawn_timer)
	else:
		_respawn_label.visible = false
		_respawn_btn.disabled = false

# ---------------------------------------------------------------------------

func _on_pad_clicked(pad) -> void:
	if GameState.state == GameState.State.GAME_OVER:
		return
	_tower_menu.show_at_pad(pad)

func _on_tower_chosen(tower_type: String, pad) -> void:
	if tower_type == "__remove__":
		var t = pad.remove_tower()
		if t != null:
			GameState.add_gold(_tower_menu.sell_value(t.tower_type))
			pass  ## sem som de menu/torre (usuário 14/12): Sfx.play("coin")
			t.queue_free()
		return
	if _map.tower_count() >= _tower_menu.MAX_TOWERS:
		return
	var script = TOWER_SCRIPTS.get(tower_type)
	if script and GameState.spend_gold(_tower_menu.get_cost(tower_type)):
		pad.place_tower(script.new())
		pass  ## sem som de menu/torre (usuário 14/12): Sfx.play("tower_build")

func _on_state_changed(new_state: GameState.State) -> void:
	if new_state == GameState.State.GAME_OVER:
		_show_game_over()

func _show_game_over() -> void:
	Sfx.stop_music()
	pass  ## som removido (usuário 14/12): Sfx.play("defeat", 0.0, 0.0)
	_show_end("A MURALHA CAIU", Styles.BLOOD.lightened(0.3))

## O Night King morreu na onda final.
func _show_victory() -> void:
	Sfx.stop_music()
	pass  ## som removido (usuário 14/12): Sfx.play("victory", 0.0, 0.0)
	_show_end("VITÓRIA", Styles.ICE)

## Tela de início (14/12/2026, usuário: "botão de iniciar com a tela igual à de game over"):
## mesmo visual da tela de fim; o jogo fica pausado até clicar. Só aparece ao abrir o jogo —
## "Jogar de novo" recarrega a cena e vai direto para a partida (GameState.started).
func _show_start() -> void:
	var canvas := _overlay("DEFENDA A MURALHA", Styles.ICE, "Iniciar", Callable())
	var btn: Button = canvas.get_meta("button")
	btn.pressed.connect(func():
		pass  ## sem som de menu/torre (usuário 14/12): Sfx.play("ui_click")
		GameState.started = true
		get_tree().paused = false
		canvas.queue_free())
	get_tree().paused = true

func _show_end(text: String, color: Color) -> void:
	var canvas := _overlay(text, color, "Jogar de novo", _restart)
	var menu := Button.new()
	menu.text = "Menu"
	menu.custom_minimum_size = Vector2(200, 46)
	menu.position = Vector2(1280 / 2.0 - 100, 420)
	menu.add_theme_font_size_override("font_size", 16)
	Styles.gold_button(menu, Styles.GOLD, Styles.GOLD.lightened(0.2))
	menu.pressed.connect(func():
		pass  ## sem som de menu/torre (usuário 14/12): Sfx.play("ui_click")
		get_tree().paused = false
		GameState.reset()
		get_tree().change_scene_to_file("res://title_screen.tscn"))
	canvas.add_child(menu)
	_tower_menu.hide_menu()
	get_tree().paused = true

## Fundo escuro + título + botão dourado (usado pelo início, vitória e derrota).
func _overlay(text: String, color: Color, btn_text: String, on_press: Callable) -> CanvasLayer:
	var canvas := CanvasLayer.new()
	canvas.layer = 10
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(canvas)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.size  = Vector2(1280, 720)
	canvas.add_child(dim)

	var title := Label.new()
	title.text = text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size     = Vector2(1280, 80)
	title.position = Vector2(0, 250)
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", color)
	canvas.add_child(title)

	var btn := Button.new()
	btn.text = btn_text
	btn.custom_minimum_size = Vector2(200, 46)
	btn.position = Vector2(1280 / 2.0 - 100, 360)
	btn.add_theme_font_size_override("font_size", 16)
	Styles.gold_button(btn, Styles.GOLD, Styles.GOLD.lightened(0.2))
	if on_press.is_valid():
		btn.pressed.connect(on_press)
	canvas.add_child(btn)
	canvas.set_meta("button", btn)
	return canvas

func _restart() -> void:
	pass  ## sem som de menu/torre (usuário 14/12): Sfx.play("ui_click")
	get_tree().paused = false
	GameState.reset()
	get_tree().reload_current_scene()


## ATALHOS DE TESTE (só no editor/debug): F1–F4 pulam para a onda 1–4 e dão 500 de ouro.
func _unhandled_key_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var keys := {KEY_F1: 1, KEY_F2: 2, KEY_F3: 3, KEY_F4: 4}
	if keys.has(event.keycode):
		GameState.add_gold(500)
		_wave_manager.debug_jump(keys[event.keycode])
		get_viewport().set_input_as_handled()
