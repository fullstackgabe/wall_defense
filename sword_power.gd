extends Control

## Poder da espada de fogo — espada DEITADA num quadro igual ao painel do HUD, no canto
## superior direito, na mesma linha de ouro/vidas (ponta para a esquerda, cabo à direita).
## Carrega matando inimigos: o fogo vai tomando a lâmina do cabo até a ponta (0–100%).
## Em 100% a borda pulsa — clique para ativar. Ativa: a espada do Jon pega fogo por FIRE_HITS
## golpes; cada golpe gasta um pouco (o fogo volta da ponta para o cabo). NÃO gasta com o tempo.
## Só os golpes do Jon carregam/gastam (dano das torres não conta). Acabou: recarrega do zero.

const Styles = preload("res://styles.gd")

signal activated
signal expired

const KILLS_TO_CHARGE := 30
const FIRE_HITS := 24         ## golpes em chamas por carga: 2 caveirões × 12 golpes (720 ÷ 60)
const BLADE_TOP := 3.0         ## ponta da lâmina no PNG (px)
const BLADE_BOTTOM := 96.0     ## onde a lâmina encontra a guarda (px)
const BLADE_X := 14.0          ## eixo da lâmina no PNG
const PAD := Vector2(10, 6)

var _kills := 0
var _active := false
var _left := 0.0
var _t := 0.0
var _icon: Texture2D
var _isz := Vector2.ZERO       ## tamanho do PNG em pé (28×130)
var _fire: CPUParticles2D
var _core: CPUParticles2D

func _ready() -> void:
	_icon = load("res://ui/sword_icon.png")
	_isz = _icon.get_size()
	## deitada: largura = altura do PNG
	var sz := Vector2(_isz.y, _isz.x) + PAD * 2.0
	size = sz
	custom_minimum_size = sz
	position = Vector2(1280 - sz.x - 12, 12)   ## mesma linha do painel de ouro/vidas
	mouse_filter = Control.MOUSE_FILTER_STOP
	_fire = _make_fire(60, 0.32, 0.22, 0.42,
		[Color(1.0, 0.8, 0.3, 0.95), Color(1.0, 0.4, 0.05, 0.75), Color(0.5, 0.08, 0.0, 0.0)])
	_core = _make_fire(35, 0.22, 0.13, 0.26,
		[Color(1.0, 1.0, 0.8, 1.0), Color(1.0, 0.75, 0.3, 0.6), Color(1.0, 0.4, 0.0, 0.0)])

func _make_fire(n: int, life: float, a: float, b: float, cols: Array) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = preload("res://soft_fire.gd").soft_tex()
	p.amount = n
	p.lifetime = life
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = Vector2(0, -1)
	p.spread = 15.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector2(0, -8)   ## chama colada na lâmina deitada (sem subir para fora)
	p.scale_amount_min = a
	p.scale_amount_max = b
	var c := Curve.new()
	c.add_point(Vector2(0, 1.0))
	c.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray(cols)
	p.color_ramp = g
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	p.emitting = false
	add_child(p)
	return p

## ponto do PNG em pé (x, y) → ponto no quadro com a espada deitada (ponta à esquerda)
func _to_panel(p: Vector2) -> Vector2:
	return PAD + Vector2(p.y, _isz.x - p.x)

func charge() -> float:
	return clampf(float(_kills) / KILLS_TO_CHARGE, 0.0, 1.0)

func is_ready() -> bool:
	return not _active and _kills >= KILLS_TO_CHARGE

func is_active() -> bool:
	return _active

func add_kill(amount: int = 1) -> void:
	if _active:
		return   ## enquanto queima não carrega
	_kills = mini(_kills + amount, KILLS_TO_CHARGE)

func end_wave() -> void:
	pass   ## o poder não termina mais com a onda (gasta com o tempo)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if is_ready():
			_active = true
			_left = FIRE_HITS
			_kills = 0
			activated.emit()

func _fill() -> float:
	return (_left / FIRE_HITS) if _active else charge()

## Cada golpe do Jon: com a espada apagada, carrega; em chamas, gasta um golpe.
func on_jon_hit(amount: int) -> void:
	if _active:
		_left -= 1.0
		if _left <= 0.0:
			_active = false
			_left = 0.0
			expired.emit()
	else:
		add_kill(amount)

func _process(delta: float) -> void:
	_t += delta
	## fogo na parte da lâmina já tomada (do cabo até a altura da carga)
	var fill := _fill()
	var y0 := BLADE_BOTTOM - (BLADE_BOTTOM - BLADE_TOP) * fill
	var a := _to_panel(Vector2(BLADE_X, y0))
	var b := _to_panel(Vector2(BLADE_X, BLADE_BOTTOM))
	for p in [_fire, _core]:
		p.position = (a + b) / 2.0 + Vector2(0, 1.0)
		p.emission_rect_extents = Vector2(maxf(1.0, (b.x - a.x) / 2.0), 1.5)
		p.emitting = fill > 0.02
	_fire.modulate.a = 1.0 if (_active or is_ready()) else clampf(0.45 + 0.55 * fill, 0.0, 1.0)
	queue_redraw()

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 6.0)
	## quadro igual ao painel do HUD; a borda pulsa laranja quando está em 100%
	var border := Styles.GOLD
	if is_ready():
		border = Styles.GOLD.lerp(Color(1.0, 0.5, 0.1), pulse)
	draw_style_box(Styles.bordered(Color(Styles.NIGHT, 0.85), border, 8, 2), Rect2(Vector2.ZERO, size))
	if _icon == null:
		return
	## espada deitada: gira o desenho -90° (ponta para a esquerda)
	draw_set_transform(PAD + Vector2(0, _isz.x), -PI / 2.0, Vector2.ONE)
	draw_texture(_icon, Vector2.ZERO)
	var fill := _fill()
	if fill > 0.0:   ## parte da lâmina tomada pelo fogo: tom de brasa
		var y0 := BLADE_BOTTOM - (BLADE_BOTTOM - BLADE_TOP) * fill
		draw_texture_rect_region(_icon, Rect2(Vector2(0, y0), Vector2(_isz.x, BLADE_BOTTOM - y0)),
			Rect2(0, y0, _isz.x, BLADE_BOTTOM - y0), Color(1.0, 0.55 + 0.2 * pulse, 0.2, 0.7))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
