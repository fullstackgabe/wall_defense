class_name EnemyBase
extends Node2D

const _PathFollower   = preload("res://path_follower.gd")
const _SpriteAnimator = preload("res://sprite_animator.gd")
const _HpBar          = preload("res://hp_bar.gd")

var max_hp: float       = 20.0
var hp: float           = 20.0
var move_speed: float   = 55.0
var lives_damage: int   = 1
var gold_reward: int    = 10
var char_folder: String = "night_king"
var sprite_px: float     = 80.0   ## tamanho do canvas do sprite no mundo (o personagem ocupa ~70%)
var is_immune: bool     = false   ## immune to normal projectiles (Night King)
var melee_damage: float = 25.0     ## dano por golpe no herói (definido no _setup de cada inimigo)
var attack_frame_time: float = 0.28  ## tempo de cada quadro do ataque (1 golpe por ciclo)
var attack_hit_frame: int = 2        ## quadro do impacto
var walk_frame_time: float = 0.12    ## tempo de cada quadro do andar
var fire_weakness: float = 1.0       ## multiplicador do dano de fogovivo (lobo: fraqueza)
var velocity: Vector2 = Vector2.ZERO ## velocidade atual (a torre de fogovivo mira à frente)

## Efeitos da torre de fogovivo: lentidão (enquanto na fumaça/ácido) e queimadura (dano por segundo).
var _slow_mult := 1.0
var _slow_t := 0.0
var _burn_dps := 0.0
var _burn_t := 0.0

func apply_slow(mult: float, seconds: float) -> void:
	_slow_mult = minf(_slow_mult if _slow_t > 0.0 else 1.0, mult)
	_slow_t = maxf(_slow_t, seconds)

func apply_burn(dps: float, seconds: float) -> void:
	_burn_dps = maxf(_burn_dps if _burn_t > 0.0 else 0.0, dps)
	_burn_t = maxf(_burn_t, seconds)

## Choque (raio do vidro de dragão): continua tirando vida por um tempo depois do raio,
## com raiozinhos roxos girando em volta.
var _shock_dps := 0.0
var _shock_t := 0.0
var _shock_fx: Node2D = null

func apply_shock(dps: float, seconds: float) -> void:
	_shock_dps = maxf(_shock_dps if _shock_t > 0.0 else 0.0, dps)
	_shock_t = maxf(_shock_t, seconds)

func _tick_shock(delta: float) -> void:
	if _shock_t > 0.0:
		_shock_t -= delta
		take_damage(_shock_dps * delta, false, crystal_resist)
		if _shock_fx == null:
			_shock_fx = preload("res://shock_fx.gd").new()
			var hh: float = -(_anim.head_y if _anim else -40.0)
			_shock_fx.height = hh
			_shock_fx.radius = clampf(hh * 0.45, 14.0, 40.0)
			add_child(_shock_fx)
	elif _shock_fx != null:
		_shock_fx.queue_free()
		_shock_fx = null

func _tick_status(delta: float) -> void:
	if _slow_t > 0.0:
		_slow_t -= delta
		if _slow_t <= 0.0:
			_slow_mult = 1.0
	_tick_shock(delta)
	if hp <= 0.0:
		return
	if _burn_t > 0.0:
		_burn_t -= delta
		take_damage(_burn_dps * delta)
	## queimando: chaminhas verdes saindo do corpo (sem piscar o personagem nem a vida)
	if _burn_t > 0.0 and _burn_fx == null:
		_burn_fx = preload("res://green_flame.gd").new()
		_burn_fx.position = Vector2(0, (_anim.head_y if _anim else -40.0) * 0.35)
		_burn_fx.scale = Vector2.ONE * 0.9
		_burn_fx.z_index = 1
		_burn_fx.modulate.a = 0.9
		add_child(_burn_fx)
	elif _burn_t <= 0.0 and _burn_fx != null:
		_burn_fx.put_out()   ## a queimadura acabou: a chama apaga
		_burn_fx = null

var _burn_fx: Sprite2D = null

const MELEE_RANGE  := 64.0   ## era 52; personagens ficaram 1,4× maiores (01/12/2026)
const MELEE_RATE   := 1.0

var _follower
var _anim
var _engaged_hero: Node2D = null

signal died(enemy, reward: int)
signal escaped(enemy, damage: int)

# ---------------------------------------------------------------------------

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("enemies")

	_follower = _PathFollower.new()
	add_child(_follower)
	_follower.reached_end.connect(_on_reached_end)

	# Hitbox for tower range detection
	var area := Area2D.new()
	area.collision_layer = 8
	area.collision_mask  = 0
	area.monitorable     = true
	area.monitoring      = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 16.0
	shape.shape = circle
	area.add_child(shape)
	add_child(area)

	_setup()

	_anim = _SpriteAnimator.new()
	add_child(_anim)
	_anim.setup(char_folder, sprite_px)
	_anim.attack_interval = attack_frame_time
	_anim.walk_interval = walk_frame_time
	_anim.hit_frame = attack_hit_frame
	_anim.attack_hit.connect(_on_attack_hit)
	add_child(_HpBar.new(func(): return hp / max_hp, _anim.head_y - 8.0))

## Override in subclass to set stats.
func _setup() -> void:
	pass

func start_path(path: Array) -> void:
	if path.is_empty():
		return
	global_position = path[0]
	_follower.setup(path, move_speed)

func get_progress() -> float:
	return _follower.get_progress()

func get_remaining() -> float:
	return _follower.get_remaining()

# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_tick_status(delta)
	if not is_inside_tree() or hp <= 0.0:
		return
	if is_instance_valid(_engaged_hero):
		if global_position.distance_to(_engaged_hero.global_position) > MELEE_RANGE * 1.5 \
				or (_engaged_hero.has_method("is_up") and not _engaged_hero.is_up()):
			_engaged_hero = null
		else:
			var dir_to_hero := _vec_to_dir(
				(_engaged_hero.global_position - global_position).normalized())
			_anim.set_dir(dir_to_hero)
			_anim.play(true)
			_anim.tick(delta * _slow_mult)
			velocity = Vector2.ZERO
			return

	_engaged_hero = null

	var hero := _find_free_hero()
	if hero != null:
		_engaged_hero = hero
		return

	## Barricada de pé no caminho: para e quebra (usa o mesmo golpe do combate com o herói).
	var bar := _find_blocking_barricade()
	if bar != null:
		_engaged_hero = bar
		return

	if _follower.is_finished():
		return
	var move: Vector2 = _follower.advance(delta * _slow_mult, self)
	velocity = move / maxf(delta, 0.0001)
	if move.length() > 0.5:
		_anim.set_dir(_vec_to_dir(move.normalized()))
	_anim.play()
	_anim.tick(delta)

func _find_free_hero() -> Node2D:
	for hero in get_tree().get_nodes_in_group("heroes"):
		if not is_instance_valid(hero):
			continue
		if global_position.distance_to(hero.global_position) > MELEE_RANGE:
			continue
		var already_engaged := false
		for e in get_tree().get_nodes_in_group("enemies"):
			if e != self and is_instance_valid(e) and e.get("_engaged_hero") == hero:
				already_engaged = true
				break
		if not already_engaged:
			return hero
	return null

func _find_blocking_barricade() -> Node2D:
	for b in get_tree().get_nodes_in_group("barricades"):
		if is_instance_valid(b) and b.is_up() \
				and global_position.distance_to(b.global_position) <= b.BLOCK_RANGE:
			return b
	return null

var barricade_mult := 1.0   ## dano extra na barricada (o Night King quebra mais rápido)

func _on_attack_hit() -> void:
	if is_instance_valid(_engaged_hero):
		var dmg := melee_damage
		if _engaged_hero.is_in_group("barricades"):
			dmg *= barricade_mult
			Sfx.play("barricade_hit", -6.0)
		elif _engaged_hero is JonSnow:
			Sfx.play("jon_hurt", -6.0)   ## o Jon levando golpe (usuário 14/12)
		else:
			Sfx.play("melee_hit", -8.0)
		_engaged_hero.take_damage(dmg)

## tower_resist: multiplica o dano de torres/projéteis/queimadura (o caveirão é quase imune);
## o golpe do Jon (from_hero) ignora.
var tower_resist := 1.0
var crystal_resist := 1.0
var hero_resist := 1.0      ## dano do golpe do Jon (o Night King é imune: só o raio do vidro de dragão o mata)   ## dano do raio do vidro de dragão (caveirão sente mais que das outras torres)

var _hurt_ms := -100000
var bone_death := false   ## true = desmonta em ossos ao morrer (bone_collapse.gd)
var die_sound := "enemy_die"   ## esqueleto: pescoço quebrando (Freesound 144159); lobo: "wolf_die"
var hurt_sound := ""   ## bichos sem som de dano; cada torre tem som de disparo + acerto (usuário 14/12)   ## vazio = sem som ao levar dano (usuário 14/12: o golpe do Jon já tem som de espada); lobo usa "wolf_hurt"   ## som de levar dano; o lobo usa "wolf_hurt" (ganido)

func take_damage(amount: float, from_hero := false, resist := -1.0) -> void:
	if hp <= 0.0:
		return   ## já morreu (evita ouro em dobro com queimadura + explosão no mesmo quadro)
	if from_hero:
		amount *= hero_resist
	else:
		amount *= tower_resist if resist < 0.0 else resist
	hp -= amount
	queue_redraw()
	## som de dano de QUALQUER fonte (Jon, flecha, fogo, raio) — usuário 14/12: "o inimigo levando
	## dano não tem som, só quando morre". Por inimigo no máx. 1 a cada 0,3 s; ticks pequenos
	## (queimadura/choque por quadro) não tocam.
	if hp > 0.0 and amount >= 1.0 and hurt_sound != "":
		var now := Time.get_ticks_msec()
		if now - _hurt_ms >= 200:
			_hurt_ms = now
			Sfx.play(hurt_sound, -2.0, 0.12)   ## mais alto (usuário 14/12: "falta som dos inimigos levando dano")
	if hp <= 0.0:
		Sfx.play(die_sound, -6.0, 0.1)
		if bone_death and _anim and _anim._sprite and get_parent():
			var fx := preload("res://bone_collapse.gd").new()
			fx.global_position = global_position
			get_parent().add_child(fx)
			fx.global_position = global_position
			fx.setup(_anim._sprite)
		died.emit(self, gold_reward)
		queue_free()

# ---------------------------------------------------------------------------

func _on_reached_end() -> void:
	Sfx.play("life_lost", -2.0, 0.0)
	escaped.emit(self, lives_damage)
	queue_free()

## Os inimigos só têm animações nas 4 direções cardeais: escolhe pelo eixo dominante do
## movimento. Antes, uma diagonal (ex.: descendo a estrada meio inclinada) virava
## "south-east" e o animador caía na animação de lado — o esqueleto descia "andando de lado".
static func _vec_to_dir(v: Vector2) -> String:
	if absf(v.x) >= absf(v.y):
		return "east" if v.x >= 0.0 else "west"
	return "south" if v.y >= 0.0 else "north"

static func _vec_to_dir8(v: Vector2) -> String:
	var deg := fmod(rad_to_deg(v.angle()) + 360.0, 360.0)
	if   deg < 22.5  or deg >= 337.5: return "east"
	elif deg < 67.5:                   return "south-east"
	elif deg < 112.5:                  return "south"
	elif deg < 157.5:                  return "south-west"
	elif deg < 202.5:                  return "west"
	elif deg < 247.5:                  return "north-west"
	elif deg < 292.5:                  return "north"
	else:                              return "north-east"

## Meio do corpo (o nó fica no pé): é para onde as flechas miram.
func body_center() -> Vector2:
	return global_position + Vector2(0.0, (_anim.head_y if _anim else -40.0) / 2.0)
