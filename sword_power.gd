extends Control

## Poder da espada de fogo — espada DEITADA num quadro igual ao painel do HUD, no canto
## superior direito, na mesma linha de ouro/vidas (ponta para a esquerda, cabo à direita).
## Carrega matando inimigos: o fogo vai tomando a lâmina do cabo até a ponta (0–100%).
## (14/12, usuário) Dá para ativar com QUALQUER quantidade de fogo, não só em 100%, e o visual é
## sempre o mesmo (sem pulsar/destacar em 100%). Ativa: cada golpe do Jon gasta o fogo que tem;
## clicar de novo apaga e guarda o que sobrou. Sem fogo não ativa. Só os golpes do Jon
## carregam/gastam (dano das torres não conta); enquanto queima não carrega.

const Styles = preload("res://styles.gd")

signal activated
signal expired

const KILLS_TO_CHARGE := 30
const FIRE_HITS := 24         ## golpes em chamas por carga: 2 caveirões × 12 golpes (720 ÷ 60)
const BLADE_TOP := 3.0         ## ponta da lâmina no PNG (px)
const BLADE_BOTTOM := 96.0     ## onde a lâmina encontra a guarda (px)
const BLADE_X := 14.0          ## eixo da lâmina no PNG
const PAD := Vector2(10, 6)
## Aviso à esquerda do quadro (usuário 22/12: "algo mais intuitivo"): aparece quando dá para acender.
const HINT_FROM := 0.25        ## com menos fogo que isso (6 golpes) não vale chamar a atenção
const HINT_FONT := 18
const HINT_ARROW := 30.0       ## espaço da seta

var _fuel := 0.0            ## fogo guardado, em golpes (0..FIRE_HITS)
var _active := false
var _t := 0.0
var _icon: Texture2D
var _isz := Vector2.ZERO       ## tamanho do PNG em pé (28×130)
var _fire: CPUParticles2D
var _core: CPUParticles2D
var _hint := 0.0               ## 0 escondido, 1 à mostra
var _hint_text := "Clique para acender"
var _hint_w := 0.0
var _beat := 0.0               ## 0 a 1, força da batida

func _ready() -> void:
	_icon = load("res://ui/sword_icon.png")
	_isz = _icon.get_size()
	## deitada: largura = altura do PNG
	var sz := Vector2(_isz.y, _isz.x) + PAD * 2.0
	size = sz
	custom_minimum_size = sz
	## mesma linha do painel de ouro/vidas, preso ao canto direito em qualquer largura de tela
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -sz.x - 12.0
	offset_right = -12.0
	offset_top = 12.0
	offset_bottom = 12.0 + sz.y
	mouse_filter = Control.MOUSE_FILTER_STOP
	if DisplayServer.is_touchscreen_available():
		_hint_text = "Toque para acender"
	_hint_w = ThemeDB.fallback_font.get_string_size(_hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, HINT_FONT).x + 24.0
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
	return clampf(_fuel / FIRE_HITS, 0.0, 1.0)

func is_ready() -> bool:
	return not _active and _fuel > 0.0

func add_kill(amount: int = 1) -> void:
	if _active:
		return   ## enquanto queima não carrega
	## 30 golpes enchem tudo (matar um caveirão manda 30 = enche de uma vez)
	_fuel = minf(_fuel + float(amount) * FIRE_HITS / KILLS_TO_CHARGE, FIRE_HITS)

func _hint_on() -> bool:
	return is_ready() and charge() >= HINT_FROM

## A frase e a seta também contam como a espada: clicar nelas acende.
func _has_point(point: Vector2) -> bool:
	var left := -(_hint_w + HINT_ARROW) if _hint_on() else 0.0
	return Rect2(left, 0.0, size.x - left, size.y).has_point(point)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if _active:
			_active = false   ## apaga e guarda o fogo que sobrou
			expired.emit()
		elif is_ready():
			_active = true
			activated.emit()

func _fill() -> float:
	return charge()

## Cada golpe do Jon: com a espada apagada, carrega; em chamas, gasta um golpe.
func on_jon_hit(amount: int) -> void:
	if _active:
		_fuel -= 1.0
		if _fuel <= 0.0:
			_active = false
			_fuel = 0.0
			expired.emit()
	else:
		add_kill(amount)

func _process(delta: float) -> void:
	_t += delta
	_hint = move_toward(_hint, 1.0 if _hint_on() else 0.0, delta * 5.0)
	## batida de coração: duas pulsadas e uma pausa, enquanto dá para acender
	pivot_offset = Vector2(size.x, size.y / 2.0)
	var c := fmod(_t, 1.3)
	_beat = _hint * maxf(exp(-pow((c - 0.18) / 0.09, 2.0)), 0.75 * exp(-pow((c - 0.46) / 0.10, 2.0)))
	scale = Vector2.ONE * (1.0 + 0.10 * _beat)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _active or is_ready() else Control.CURSOR_ARROW
	## fogo na parte da lâmina já tomada (do cabo até a altura da carga)
	var fill := _fill()
	var y0 := BLADE_BOTTOM - (BLADE_BOTTOM - BLADE_TOP) * fill
	var a := _to_panel(Vector2(BLADE_X, y0))
	var b := _to_panel(Vector2(BLADE_X, BLADE_BOTTOM))
	for p in [_fire, _core]:
		p.position = (a + b) / 2.0 + Vector2(0, 1.0)
		p.emission_rect_extents = Vector2(maxf(1.0, (b.x - a.x) / 2.0), 1.5)
		p.emitting = fill > 0.02
	_fire.modulate.a = 1.0   ## sempre igual (sem destaque em 100%)
	queue_redraw()

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 6.0)
	## quadro igual ao painel do HUD; brilha em laranja a cada batida quando dá para acender
	var border := Styles.GOLD.lerp(Color(1.0, 0.62, 0.18), _hint)
	for i in 3:
		if _beat > 0.05:
			draw_style_box(Styles.bordered(Color.TRANSPARENT, Color(1.0, 0.55, 0.1, _beat * (0.45 - 0.13 * i)), 10 + i * 3, 3),
				Rect2(Vector2.ZERO, size).grow(3.0 + i * 3.0))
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
	if _hint > 0.0:
		_draw_hint()

func _draw_hint() -> void:
	var fire := Color(1.0, 0.62, 0.18, _hint)
	var box := Rect2(-HINT_ARROW - _hint_w, 3.0, _hint_w, size.y - 6.0)
	draw_style_box(Styles.bordered(Color(Styles.NIGHT, 0.85 * _hint), fire, 8, 2), box)
	var font := ThemeDB.fallback_font
	var base := box.position.y + (box.size.y + font.get_ascent(HINT_FONT) - font.get_descent(HINT_FONT)) / 2.0
	draw_string(font, Vector2(box.position.x, base), _hint_text, HORIZONTAL_ALIGNMENT_CENTER, _hint_w, HINT_FONT, Color(1.0, 0.95, 0.85, _hint))
	## seta em pixels grandes, indo e vindo na direção da espada
	var x := -HINT_ARROW + 6.0 + roundf(2.0 + 3.0 * sin(_t * 7.0))
	var y := size.y / 2.0
	for i in 5:
		draw_rect(Rect2(x + i * 3.0, y - (5 - i) * 3.0, 3.0, (5 - i) * 6.0), fire)
