class_name WildfireFireball
extends Node2D

## Bola de chama de fogovivo: voa em arco (com rastro de fogo verde) até o chão onde o alvo
## estava e explode em área. Deixa fumaça e ácido verdes no chão por ZONE_TIME s:
##  - quem está na zona fica LENTO (SLOW_MULT na velocidade);
##  - quem é atingido pela explosão ou passa pela zona pega QUEIMADURA (BURN_DPS por BURN_TIME s).
## Lobos levam mais dano (EnemyBase.fire_weakness).

const ARC_HEIGHT := 110.0
const RADIUS     := 70.0
const ZONE_TIME  := 4.0
const SLOW_MULT  := 0.45
const BURN_DPS   := 6.0
const BURN_TIME  := 4.0   ## continua queimando depois que o inimigo sai do alcance (o lobo foge, mas queima)
const GREEN      := Color(0.45, 1.0, 0.25)
const _SoftFire = preload("res://soft_fire.gd")
const _DoomFire = preload("res://doom_fire.gd")
const _GreenFlame = preload("res://green_flame.gd")

var _ball: Sprite2D
var _ball_frames: Array = []
var _prev := Vector2.ZERO
var _age := 0.0
var damage: float = 12.0
var boss_mult: float = 0.5
var flight_time: float = 0.9
var _from: Vector2
var _to: Vector2
var _t := 0.0

func setup(from: Vector2, to: Vector2, dmg: float, boss: float) -> void:
	_from = from
	_to = to
	damage = dmg
	boss_mult = boss
	flight_time = clampf(from.distance_to(to) / 340.0, 0.5, 1.2)

func _ready() -> void:
	z_index = 20
	global_position = _from
	## bola de fogo desenhada pela IA (8 quadros, cauda para trás), gira na direção do voo
	for i in 8:
		_ball_frames.append(load("res://fx/wildfire_ball/frame_%03d.png" % i))
	_ball = Sprite2D.new()
	_ball.texture = _ball_frames[0]
	_ball.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ball.offset = Vector2(-14, 0)   ## o miolo (x 46 do PNG 64×32) fica no nó
	_ball.scale = Vector2.ONE * 0.9
	add_child(_ball)
	_prev = _from

static func _ramp(cols: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray(cols)
	return g

func _process(delta: float) -> void:
	_t += delta / flight_time
	if _t >= 1.0:
		_explode()
		return
	var p := _from.lerp(_to, _t)
	p.y -= sin(_t * PI) * ARC_HEIGHT
	_age += delta
	if _ball:
		_ball.texture = _ball_frames[int(_age / 0.06) % _ball_frames.size()]
		var v := p - _prev
		if v.length() > 0.01:
			_ball.rotation = v.angle()   ## cauda sempre para trás
	_prev = p
	global_position = p
	queue_redraw()

func _draw() -> void:
	## bola de fogo: miolo claro + halo verde pulsando
	## só um brilho suave em volta (a bola em si é o sprite da IA)
	var pulse := 1.0 + 0.15 * sin(_age * 40.0)
	draw_circle(Vector2.ZERO, 13.0 * pulse, Color(0.4, 1.0, 0.2, 0.18))

func _explode() -> void:
	Sfx.play("fire_explode", -4.0, 0.1)   ## som de torre de volta (usuário 14/12)
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.global_position.distance_to(_to) <= RADIUS:
			e.take_damage(damage * _mult(e))
			if e.has_method("apply_burn"):
				e.apply_burn(BURN_DPS * _mult(e), BURN_TIME)
	var fx := WildfireZone.new()
	fx.position = _to
	fx.radius = RADIUS
	fx.boss_mult = boss_mult
	get_parent().add_child(fx)
	queue_free()

func _mult(e) -> float:
	return WildfireFireball.fire_mult(e, boss_mult)

static func fire_mult(e, boss: float) -> float:
	var m = e.get("fire_weakness")
	return (m if m != null else 1.0) * (boss if e is NightKing else 1.0)


## Explosão + zona de fumaça/ácido verde: lentidão e queimadura em quem está dentro.
class WildfireZone extends Node2D:
	var radius := 70.0
	var boss_mult := 0.5
	var _t := 0.0
	var _fires: Array = []
	var _smoke: CPUParticles2D

	func _ready() -> void:
		## no chão, ordenado pela altura (y-sort do mapa): torres e muralha mais à frente ficam por cima
		z_index = 0
		_burst()
		## fogo no chão: chamas verdes animadas (desenhadas pela IA) espalhadas na área
		var rng := RandomNumberGenerator.new()
		var spots := [Vector2.ZERO]
		for i in 6:
			var ang := TAU * i / 6.0 + rng.randf_range(-0.35, 0.35)
			var rr := radius * rng.randf_range(0.4, 0.75)
			spots.append(Vector2(cos(ang) * rr, sin(ang) * rr * 0.45))
		spots.sort_custom(func(a, b): return a.y < b.y)   ## as de trás primeiro
		for p in spots:
			var f = WildfireFireball._GreenFlame.new()
			f.position = p + Vector2(0, 6)
			f.scale = Vector2.ONE * rng.randf_range(1.0, 1.5) * (1.25 if p == Vector2.ZERO else 1.0)
			add_child(f)
			_fires.append(f)
		_smoke = _make(30, 1.6, 0.3, 0.7, [Color(0.45, 0.8, 0.35, 0.35), Color(0.3, 0.5, 0.28, 0.22), Color(0.25, 0.35, 0.25, 0.0)])
		_smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		_smoke.emission_sphere_radius = radius * 0.6
		_smoke.direction = Vector2(0, -1)
		_smoke.spread = 50.0
		_smoke.initial_velocity_min = 10.0
		_smoke.initial_velocity_max = 28.0
		var c := Curve.new()
		c.add_point(Vector2(0, 0.5))
		c.add_point(Vector2(1, 1.4))
		_smoke.scale_amount_curve = c
		_smoke.texture = WildfireFireball._SoftFire.soft_tex()
		_smoke.emitting = true
		add_child(_smoke)

	func _make(amount: int, life: float, a: float, b: float, cols: Array) -> CPUParticles2D:
		var p := CPUParticles2D.new()
		p.amount = amount
		p.lifetime = life
		p.local_coords = false
		p.scale_amount_min = a
		p.scale_amount_max = b
		p.color_ramp = WildfireFireball._ramp(cols)
		p.gravity = Vector2(0, -20)
		return p

	func _burst() -> void:
		var p := _make(70, 0.7, 0.25, 0.6, [Color(1, 1, 0.8, 1), Color(0.5, 1.0, 0.25, 0.9), Color(0.1, 0.5, 0.05, 0.0)])
		p.texture = WildfireFireball._SoftFire.soft_tex()
		p.one_shot = true
		p.explosiveness = 1.0
		p.spread = 180.0
		p.initial_velocity_min = 110.0
		p.initial_velocity_max = 300.0
		p.damping_min = 200.0
		p.damping_max = 300.0
		p.emitting = true
		add_child(p)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t < WildfireFireball.ZONE_TIME:
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e.global_position.distance_to(global_position) <= radius:
					if e.has_method("apply_slow"):
						e.apply_slow(WildfireFireball.SLOW_MULT, 0.25)
					if e.has_method("apply_burn"):
						e.apply_burn(WildfireFireball.BURN_DPS * WildfireFireball.fire_mult(e, boss_mult), WildfireFireball.BURN_TIME)
		else:
			for f in _fires:
				if is_instance_valid(f):
					f.put_out()     ## as chamas encolhem e somem
			_smoke.emitting = false
		if _t > WildfireFireball.ZONE_TIME + 2.0:
			queue_free()

	func _draw() -> void:
		var flash := clampf(1.0 - _t / 0.35, 0.0, 1.0)
		if flash > 0.0:
			draw_circle(Vector2.ZERO, radius * (0.6 + 0.4 * (1.0 - flash)), Color(0.7, 1.0, 0.4, 0.55 * flash))
		## sem a poça/sombra verde no chão (usuário: "tire essa sombra verde")
