class_name WildfireTower
extends "res://archer_tower.gd"

## Torre de Piromante (fogovivo): mesmo corpo de pedra das outras torres, com um braseiro de
## fogo verde no topo. Lança bolas de chama verde em arco; elas explodem em área, deixam
## fumaça e ácido verdes no chão (LENTIDÃO enquanto o inimigo está ali) e QUEIMADURA que
## continua por alguns segundos. Lobos têm fraqueza a fogovivo (EnemyBase.fire_weakness).

const _Fireball = preload("res://wildfire_barrel.gd")
const _SoftFire = preload("res://soft_fire.gd")

func _init() -> void:
	tower_type   = "wildfire"
	DAMAGE       = 12.0      ## na explosão, em todos no raio
	RANGE_PX     = 320.0
	FIRE_RATE    = 3.6   ## 2.4 → 3.6 s entre bolas (usuário: "tem que demorar mais pra jogar a bomba")
	boss_mult    = 0.15  ## fere pouco o Night King (ninguém é imune; o vidro de dragão é que mata)
	sprite_path  = "res://characters/wildfire_tower/body.png"   ## corpo da de flecha, sem neve e chamuscado no alto
	top_sprite_path = ""      ## sem braseiro: o topo é uma chama verde viva (partículas, _build_flame)
	turret_folder = ""
	icon_path    = "res://characters/wildfire_tower/icon.png"

var _flame_pos := Vector2.ZERO
var _flame_sprite: Node2D

func _process(delta: float) -> void:
	super._process(delta)

func _ready() -> void:
	super._ready()
	_build_flame()

## Topo da torre: fumaça em volta, chama em camadas (miolo claro + chama externa trêmula)
## e faíscas que saltam da boca. Tudo partícula (animado pelo jogo).
func _build_flame() -> void:
	if _sprite == null:
		return
	var tex_size := Vector2(_sprite.texture.get_size())
	var k := _sprite.scale.x
	_flame_pos = _sprite.position + (Vector2(40, 28) - tex_size / 2.0) * k   ## centro da boca no PNG do corpo

	## fumaça escura esverdeada subindo em volta do topo (atrás da chama)
	var smoke := _make_fx(26, 2.6, 10.0, 22.0, [Color(0.18, 0.25, 0.18, 0.0), Color(0.2, 0.3, 0.2, 0.45), Color(0.15, 0.2, 0.15, 0.0)])
	smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	smoke.emission_rect_extents = Vector2(30, 6)
	smoke.position += Vector2(0, 6)
	smoke.direction = Vector2(0, -1)
	smoke.spread = 35.0
	smoke.initial_velocity_min = 10.0
	smoke.initial_velocity_max = 28.0
	smoke.gravity = Vector2(6, -8)   ## sobe devagar e deriva um pouco
	smoke.scale_amount_curve = _curve(0.5, 1.8)
	smoke.texture = _SoftFire.soft_tex()
	smoke.scale_amount_min /= 20.0
	smoke.scale_amount_max /= 20.0
	smoke.z_index = 0
	smoke.free()   ## sem fumaça escura atrás da chama (usuário: "essa sombra tá ridícula")

	## brilho verde
	var glow := _make_fx(10, 1.2, 16.0, 26.0, [Color(0.5, 1.0, 0.3, 0.25), Color(0.3, 0.9, 0.2, 0.12), Color(0.2, 0.6, 0.1, 0.0)])
	glow.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	glow.emission_sphere_radius = 10.0
	glow.initial_velocity_max = 5.0
	glow.texture = _SoftFire.soft_tex()
	glow.scale_amount_min /= 16.0
	glow.scale_amount_max /= 16.0
	add_child(glow)

	## chama de partículas suaves saindo de dentro do topo (atrás do corpo: a base fica escondida)
	var fire = _SoftFire.new()
	fire.width = 10.0 * k
	fire.height = 24.0 * k
	fire.size = 0.55 * k
	fire.amount = 40
	fire.position = _flame_pos + Vector2(0, 1.0 * k)
	add_child(fire)
	move_child(fire, _sprite.get_index())   ## desenhado antes da torre → a torre fica por cima

	## faíscas: pontinhos brilhantes que saltam e caem
	var sparks := _make_fx(10, 1.1, 1.5, 2.5, [Color(1.0, 1.0, 0.85, 1.0), Color(0.6, 1.0, 0.4, 1.0), Color(0.3, 0.9, 0.2, 0.0)])
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(10, 2)
	sparks.direction = Vector2(0, -1)
	sparks.spread = 40.0
	sparks.initial_velocity_min = 70.0
	sparks.initial_velocity_max = 130.0
	sparks.gravity = Vector2(0, 140)
	sparks.explosiveness = 0.2
	sparks.randomness = 0.8
	sparks.z_index = 3
	add_child(sparks)

func _curve(a: float, b: float) -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, a))
	c.add_point(Vector2(1, b))
	return c

func _make_fx(amount: int, life: float, a: float, b: float, cols: Array) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = life
	p.position = _flame_pos
	p.scale_amount_min = a
	p.scale_amount_max = b
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray(cols)
	p.color_ramp = g
	p.gravity = Vector2.ZERO
	p.z_index = 1
	p.emitting = true
	return p

func _shoot(target: Node2D) -> void:
	var b = _Fireball.new()
	var from: Vector2 = global_position + _flame_pos + Vector2(0, -18)   ## sai do meio da chama
	## mira onde o inimigo vai estar quando a bola cair (o lobo é rápido)
	var aim: Vector2 = target.global_position
	var v = target.get("velocity")
	if v != null:
		var tflight := clampf(from.distance_to(aim) / 340.0, 0.5, 1.2)
		aim += v * tflight * 0.9
	b.setup(from, aim, DAMAGE, boss_mult)
	Sfx.play("fire_launch", -8.0)   ## som de torre de volta (usuário 14/12)
	get_parent().get_parent().add_child(b)
