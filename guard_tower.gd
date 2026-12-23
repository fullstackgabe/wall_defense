class_name GuardTower
extends ArcherTower

## Torre de soldados: não atira. Mantém 3 guardiões num posto da estrada. Clicar na torre e depois
## no chão (tower_menu.gd) muda o posto, sempre dentro do alcance.

const GUARDS    := ["guard_axe", "guard_spear", "guard_sword"]
const RESPAWN   := 30.0        ## s até cada guardião morto voltar sozinho; igual ao herói (main.RESPAWN_DELAY)
const DOOR      := Vector2(0, 22)
const MIN_Y     := 604.0       ## logo abaixo da guarita: posto sempre do lado de dentro da muralha
const MAX_Y     := 850.0
## Formação de batalha: um na frente (de onde o inimigo vem) e dois atrás, um de cada lado.
const FRONT     := 28.0
const BACK      := 16.0
const SIDE      := 40.0
const BLUE      := Color(0.55, 0.85, 1.0)

var rally := Vector2.ZERO
var _guards: Array = [null, null, null]
var _wait: Array = [0.0, 0.0, 0.0]
var _started := false
var _choosing := false
var _up := false               ## formação virada para cima (senão, de lado)
var _orders := 0
var aim := Vector2.ZERO        ## onde o mouse está (tower_menu.gd)
var _t := 0.0
var _ground: Node2D            ## alcance e marca do posto: no chão, embaixo dos bonecos

func _init() -> void:
	tower_type = "barracks"
	DAMAGE = Guard.GUARD_DAMAGE
	RANGE_PX = 240.0
	TOWER_HEIGHT_PX = 247.0    ## o corpo de pedra fica igual ao das outras; o resto é a bandeira
	sprite_path = "res://characters/guard_tower/body.png"
	icon_path = sprite_path
	turret_folder = ""

func _build_range_area() -> void:   ## não mira em ninguém
	_ground = Node2D.new()
	_ground.z_index = -1
	_ground.draw.connect(_draw_ground)
	add_child(_ground)

func _map() -> Node2D:
	return get_parent().get_parent()

func _process(delta: float) -> void:
	_t += delta
	if not _started:
		_started = true
		rally = clamp_rally(_nearest_road(global_position))
	for i in GUARDS.size():
		if is_instance_valid(_guards[i]) and _guards[i].is_up():
			continue
		_wait[i] -= delta
		if _wait[i] <= 0.0:
			_spawn(i)
	if _choosing:
		_ground.queue_redraw()

func _spawn(i: int) -> void:
	var g := Guard.new()
	g.folder = GUARDS[i]
	g.flank = [0.0, 1.0, -1.0][i]
	g.position = global_position + DOOR
	_map().add_child(g)
	g.died.connect(func(): _wait[i] = RESPAWN)
	_guards[i] = g
	g.go_to(formation(rally)[i], rally, facing(rally))

## Vendida ou destruída pelo dragão: os guardiões somem junto.
func _exit_tree() -> void:
	for g in _guards:
		if is_instance_valid(g):
			g.queue_free()

# ---------------------------------------------------------------------------
# Posto

## Cada clique alterna: 1º de lado, 2º para cima, 3º de lado…
func set_rally(p: Vector2) -> void:
	rally = clamp_rally(p)
	aim = rally
	_orders += 1
	_up = _orders % 2 == 0
	var spots := formation(rally)
	for i in GUARDS.size():
		if is_instance_valid(_guards[i]) and _guards[i].is_up():
			_guards[i].go_to(spots[i], rally, facing(rally))

## Ponto permitido mais perto do clique: dentro do alcance e do lado de dentro da muralha.
func clamp_rally(p: Vector2) -> Vector2:
	p = global_position + (p - global_position).limit_length(RANGE_PX)
	p.y = clampf(p.y, MIN_Y, MAX_Y)
	return p

func formation(at: Vector2) -> Array:
	var f := facing(at)
	var s := f.orthogonal()
	return [at + f * FRONT, at - f * BACK + s * SIDE, at - f * BACK - s * SIDE].map(
		func(p): return Vector2(p.x, maxf(p.y, MIN_Y - 10.0)))

## Trecho de estrada mais perto: [ponto na estrada, direção de onde o inimigo vem].
func _road(p: Vector2) -> Array:
	var best := [p, Vector2.UP]
	var best_d := INF
	for lane in ["A", "B", "C"]:
		var path: Array = _map().get_full_path(lane)
		for i in range(1, path.size()):
			var q := Geometry2D.get_closest_point_to_segment(p, path[i - 1], path[i])
			if q.y < MIN_Y:
				continue
			if p.distance_to(q) < best_d:
				best_d = p.distance_to(q)
				best = [q, (path[i - 1] - path[i]).normalized()]
	return best

func _nearest_road(p: Vector2) -> Vector2:
	return _road(p)[0]

## Para onde a formação olha: de lado (para o portão, de onde o inimigo vem) ou para cima.
func facing(at: Vector2) -> Vector2:
	if _up:
		return Vector2.UP
	return Vector2.RIGHT if at.x < 800.0 else Vector2.LEFT

# ---------------------------------------------------------------------------
# Escolha do posto (ligada pelo menu da torre)

func set_choosing(on: bool) -> void:
	_choosing = on
	aim = rally
	_ground.queue_redraw()

func _draw_ground() -> void:
	if not _choosing:
		return
	_ground.draw_circle(Vector2.ZERO, RANGE_PX, Color(BLUE, 0.10))
	_ground.draw_arc(Vector2.ZERO, RANGE_PX, 0.0, TAU, 96, Color(BLUE, 0.75), 3.0)
	## uma bolinha só, no centro de onde eles vão ficar
	var a := 0.8 + 0.2 * sin(_t * 6.0)
	_ground.draw_set_transform(clamp_rally(aim) - global_position, 0.0, Vector2(1.0, 0.55))
	_ground.draw_circle(Vector2.ZERO, 26.0, Color(BLUE, a * 0.4))
	_ground.draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 32, Color(0.85, 0.96, 1.0, a), 4.0)
	_ground.draw_set_transform(Vector2.ZERO)
