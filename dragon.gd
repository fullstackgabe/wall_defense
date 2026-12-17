class_name IceDragon
extends Node2D

## Dragão de gelo da onda final: cruza o mapa da esquerda para a direita, congela e
## destrói até 2 torres no caminho e vai embora. Não é alvo de nada. Ao sair, `gone`.

signal gone

const FRAMES      := 8
const FRAME_TIME  := 0.11
const SPEED       := 260.0          ## px/s
const FLY_Y       := 400.0          ## altura do voo (em cima da Muralha)
const SCALE       := 2.1            ## dragão de 199 px → ~420 px no mundo
const MOUTH       := Vector2(77, 22) ## boca relativa ao centro do PNG de 256 px
const TARGETS     := 2
const BREATH_TIME := 1.2
const BREATH_REACH := 230.0   ## para a essa distância (em x) antes da torre: o jato fica longo e na diagonal

var _sprite: Sprite2D
var _tex: Array = []
var _frame := 0
var _t := 0.0
var _targets: Array = []     ## [pad, tower]
var _beam: Line2D          ## jato largo (abre da boca até a torre)
var _core: Line2D          ## miolo branco
var _shards: CPUParticles2D   ## estilhaços de gelo saindo da boca
var _smoke: CPUParticles2D    ## fumaça gelada junto do jato
var _hit_frost: CPUParticles2D   ## nuvem de gelo na torre (no mapa, não anda com o dragão)
var _hit_smoke: CPUParticles2D
var _burning = null          ## [pad, tower, tempo]
var _ice_fx = null            ## ice_fx.gd na torre que está congelando

func _ready() -> void:
	z_index = 150
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in FRAMES:
		_tex.append(load("res://characters/dragon/fly/frame_%03d.png" % i))
	_sprite = Sprite2D.new()
	_sprite.texture = _tex[0]
	_sprite.scale = Vector2.ONE * SCALE
	add_child(_sprite)
	_build_breath()
	position = Vector2(-300.0 - _side(), FLY_Y)
	Sfx.play("dragon_roar", -2.0, 0.0)   ## rugido ao entrar (usuário 14/12)   ## Freesound CC0, escolha do usuário 15/12

## pads: os slots do mapa. Escolhe até TARGETS torres e as ordena pela ordem de passagem.
func pick_targets(pads: Array) -> void:
	var built := pads.filter(func(p): return not p.is_free())
	built.shuffle()
	built = built.slice(0, TARGETS)
	built.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	for p in built:
		_targets.append([p, p.tower])

func _process(delta: float) -> void:
	_t += delta
	if _t >= FRAME_TIME:
		_t -= FRAME_TIME
		_frame = (_frame + 1) % FRAMES
		_sprite.texture = _tex[_frame]

	if _burning != null:
		_tick_burn(delta)
		return   ## paira enquanto congela a torre

	position.x += SPEED * delta
	if not _targets.is_empty():
		var p = _targets[0][0]
		if not is_instance_valid(_targets[0][1]) or p.tower != _targets[0][1]:
			_targets.pop_front()   ## a torre já foi vendida
		elif _mouth_global().x >= p.global_position.x - BREATH_REACH:
			_burning = [p, _targets.pop_front()[1], 0.0]
			Sfx.play("dragon_breath", -4.0, 0.05)   ## sopro de gelo   ## Freesound CC0, escolha do usuário 15/12
			## estaciona o efeito de impacto no alvo já agora (só liga 0,25 s depois):
			## evita partículas "voando" do canto superior esquerdo até a torre
			for fx in [_hit_frost, _hit_smoke]:
				if fx.is_inside_tree():
					fx.global_position = _burning[1].global_position + Vector2(0, -50)
	if position.x > 1600.0 + 450.0 + _side():
		gone.emit()
		_hit_frost.queue_free()
		_hit_smoke.queue_free()
		queue_free()

## Quanto a tela mostra além de cada lado do mapa (0 em 16:9): ele entra e sai fora da vista.
func _side() -> float:
	return maxf(0.0, (get_viewport_rect().size.x * 896.0 / 720.0 - 1600.0) / 2.0)

func _mouth_global() -> Vector2:
	return global_position + MOUTH * SCALE

func _tick_burn(delta: float) -> void:
	var pad = _burning[0]
	var tower = _burning[1]
	_burning[2] += delta
	if not is_instance_valid(tower):
		_burning = null
		_stop_breath()
		return
	var target: Vector2 = tower.global_position + Vector2(0, -50)
	_aim_breath(target, _burning[2])
	## cristais de gelo crescendo em volta da torre (arte da IA)
	if _ice_fx == null or not is_instance_valid(_ice_fx):
		_ice_fx = preload("res://ice_fx.gd").new()
		get_parent().add_child(_ice_fx)
		_ice_fx.global_position = tower.global_position + Vector2(0, 6)
	_ice_fx.grow = clampf((_burning[2] - 0.2) / (BREATH_TIME - 0.2), 0.0, 1.0)
	tower.modulate = Color(1, 1, 1).lerp(Color(0.45, 0.8, 1.3), minf(1.0, _burning[2] / BREATH_TIME))
	if _burning[2] >= BREATH_TIME:
		## guarda a posição ANTES de tirar a torre do slot: fora da árvore a posição global
		## vira (0,0) e os estilhaços nasciam no canto superior esquerdo da tela
		var hit_at: Vector2 = tower.global_position + Vector2(0, -50)
		if pad.tower == tower:
			pad.remove_tower()
		tower.queue_free()
		Sfx.play("ice_crack", -4.0, 0.05)   ## torre congelada quebrando   ## Freesound CC0, escolha do usuário 15/12
		if _ice_fx and is_instance_valid(_ice_fx):
			_ice_fx.shatter()   ## os cristais trincam e estouram
			_ice_fx = null
		else:
			_shatter(hit_at)
		_stop_breath()
		_burning = null

# --- sopro de gelo --------------------------------------------------------------

static func _ramp(cols: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(range(cols.size()).map(func(i): return float(i) / (cols.size() - 1)))
	g.colors = PackedColorArray(cols)
	return g

static func _curve(points: Array) -> Curve:
	var c := Curve.new()
	for p in points:
		c.add_point(p)
	return c

func _particles(amount: int, life: float, size_a: float, size_b: float, cols: Array) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.scale_amount_min = size_a
	p.scale_amount_max = size_b
	p.color_ramp = _ramp(cols)
	p.gravity = Vector2.ZERO
	return p

func _build_breath() -> void:
	_beam = Line2D.new()
	_beam.width = 60.0
	_beam.width_curve = _curve([Vector2(0, 0.25), Vector2(1, 1.0)])
	_beam.gradient = _ramp([Color(0.85, 0.97, 1.0, 0.95), Color(0.45, 0.82, 1.0, 0.75), Color(0.6, 0.9, 1.0, 0.35)])
	_beam.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_beam.end_cap_mode = Line2D.LINE_CAP_ROUND
	_beam.visible = false
	add_child(_beam)
	_core = Line2D.new()
	_core.width = 14.0
	_core.width_curve = _curve([Vector2(0, 0.4), Vector2(1, 1.0)])
	_core.default_color = Color(1, 1, 1, 0.9)
	_core.visible = false
	add_child(_core)

	_shards = _particles(110, 0.55, 3.0, 7.0, [Color(1, 1, 1, 1), Color(0.6, 0.9, 1.0, 0.9), Color(0.4, 0.75, 1.0, 0.0)])
	_shards.spread = 9.0
	_shards.initial_velocity_min = 520.0
	_shards.initial_velocity_max = 700.0
	add_child(_shards)

	_smoke = _particles(160, 1.3, 14.0, 30.0, [Color(0.95, 0.98, 1.0, 0.8), Color(0.8, 0.9, 0.98, 0.55), Color(0.75, 0.85, 0.95, 0.0)])
	_smoke.spread = 14.0
	_smoke.initial_velocity_min = 300.0
	_smoke.initial_velocity_max = 520.0
	_smoke.damping_min = 150.0
	_smoke.damping_max = 260.0
	_smoke.scale_amount_curve = _curve([Vector2(0, 0.4), Vector2(1, 2.0)])
	_smoke.gravity = Vector2(0, -25)
	add_child(_smoke)

	_hit_frost = _particles(80, 0.8, 3.0, 8.0, [Color(1, 1, 1, 1), Color(0.55, 0.88, 1.0, 0.8), Color(0.5, 0.8, 1.0, 0.0)])
	_hit_frost.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_hit_frost.emission_sphere_radius = 26.0
	_hit_frost.spread = 180.0
	_hit_frost.initial_velocity_min = 60.0
	_hit_frost.initial_velocity_max = 180.0
	_hit_frost.gravity = Vector2(0, 120)
	_hit_smoke = _particles(110, 1.8, 18.0, 40.0, [Color(0.95, 0.98, 1.0, 0.75), Color(0.82, 0.9, 0.97, 0.45), Color(0.8, 0.88, 0.95, 0.0)])
	_hit_smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_hit_smoke.emission_sphere_radius = 36.0
	_hit_smoke.spread = 180.0
	_hit_smoke.initial_velocity_min = 40.0
	_hit_smoke.initial_velocity_max = 120.0
	_hit_smoke.gravity = Vector2(0, -30)
	_hit_smoke.scale_amount_curve = _curve([Vector2(0, 0.6), Vector2(1, 1.8)])
	for p in [_hit_frost, _hit_smoke]:
		p.z_index = 149
		p.z_as_relative = false
	call_deferred("_attach_hit_fx")

func _attach_hit_fx() -> void:
	get_parent().add_child(_hit_frost)
	get_parent().add_child(_hit_smoke)
	for fx in [_hit_frost, _hit_smoke]:
		fx.global_position = Vector2(-500, -500)   ## fora da tela até ter um alvo

## t = tempo desde o começo do sopro (o jato cresce no começo).
func _aim_breath(target: Vector2, t: float) -> void:
	var mouth := MOUTH * SCALE
	var end := to_local(target)
	var grow := clampf(t / 0.25, 0.0, 1.0)
	var tip := mouth.lerp(end, grow)
	var wob := sin(t * 40.0) * 3.0
	for l in [_beam, _core]:
		l.visible = true
		l.points = PackedVector2Array([mouth, mouth.lerp(tip, 0.5) + Vector2(0, wob), tip])
	var dir := (end - mouth).normalized()
	for p in [_shards, _smoke]:
		p.position = mouth
		p.direction = dir
		p.emitting = true
	_shards.lifetime = maxf(0.2, mouth.distance_to(end) / 610.0)
	if grow >= 1.0:
		for p in [_hit_frost, _hit_smoke]:
			if not p.is_inside_tree():
				continue
			if not p.emitting:
				## posiciona ANTES de ligar e reinicia: senão as primeiras partículas nascem
				## onde o nó estava (no começo, (0,0) = canto superior esquerdo da tela)
				p.global_position = target
				p.restart()
			p.global_position = target
			p.emitting = false   ## substituído pela nuvem de gelo da IA (ice_fx.gd)

func _stop_breath() -> void:
	_beam.visible = false
	_core.visible = false
	for p in [_shards, _smoke, _hit_frost, _hit_smoke]:
		p.emitting = false

## Torre quebrou: explosão de estilhaços de gelo (some sozinha).
func _shatter(at: Vector2) -> void:
	var p := _particles(90, 0.9, 3.0, 9.0, [Color(1, 1, 1, 1), Color(0.55, 0.88, 1.0, 0.9), Color(0.5, 0.8, 1.0, 0.0)])
	p.one_shot = true
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 150.0
	p.initial_velocity_max = 380.0
	p.gravity = Vector2(0, 420)
	p.z_index = 151
	p.z_as_relative = false
	get_parent().add_child(p)
	p.global_position = at   ## já dentro da árvore: posição certa antes de emitir
	p.restart()
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)
