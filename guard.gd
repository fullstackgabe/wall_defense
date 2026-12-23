class_name Guard
extends JonSnow

## Guardião da torre de soldados (guard_tower.gd). Usa o movimento e o desvio da muralha do herói,
## mas não obedece ao clique no mapa: fica no posto dado pela torre, sai para lutar com quem chega
## perto do posto e volta.

const GUARD_HP     := JonSnow.MAX_HP   ## a mesma vida do herói (usuário)
const GUARD_DAMAGE := 6.0      ## menos que o herói (15); um golpe só não mata ninguém
const ART_SCALE    := 0.7      ## 70% do desenho, no mesmo padrão do Jon (usuário 23/12)
const LEASH        := 125.0    ## só luta com inimigo a até isso do centro da formação (os 3 no mesmo)
const REGEN_AFTER  := 5.0
const REGEN        := 0.10     ## fração da vida por segundo fora de combate

signal died

var folder := "guard_axe"
var post := Vector2.ZERO
var center := Vector2.ZERO
var look := "south"            ## para onde olha parado no posto
var _idle := {}                ## direção → desenho parado
var flank := 0.0               ## 0 na frente, 1 e -1 pelos lados: cada um ataca de um ponto
var _helping := false          ## ajudando um colega num inimigo que não é dele
var _marching := false         ## indo para um posto novo: não para para lutar

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 0
	collision_mask = 1
	hp = GUARD_HP
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = BODY_RADIUS
	shape.shape = circle
	add_child(shape)
	add_to_group("heroes")   ## os inimigos param para lutar com quem está neste grupo
	_anim = _SpriteAnimator.new()
	add_child(_anim)
	var art: Texture2D = load("res://characters/%s/stopped.png" % folder)
	_anim.setup(folder, art.get_width() * ART_SCALE)
	_anim.attack_interval = 0.14   ## 8 quadros: um golpe no mesmo tempo do herói (4 × 0,28)
	_anim.hit_frame = 4
	for d in ["south", "west", "north", "east"]:
		_idle[d] = load("res://characters/%s/idle/%s.png" % [folder, d])
	_anim.attack_hit.connect(_on_attack_hit)
	var bar := _HpBar.new(func(): return hp / GUARD_HP, _anim.head_y - 6.0)
	bar.color_full = Color(0.1, 0.7, 0.9)
	bar.low_below = 0.3
	bar.scale.x = 0.7
	add_child(bar)

func go_to(p: Vector2, c: Vector2, facing: Vector2) -> void:
	look = EnemyBase._vec_to_dir(facing)
	post = p
	center = c
	_marching = true
	_locked_target = null
	_set_destination(p)

func _physics_process(delta: float) -> void:
	if hp <= 0.0:
		return
	_since_combat += delta
	if _since_combat >= REGEN_AFTER:
		hp = minf(GUARD_HP, hp + GUARD_HP * REGEN * delta)
	if _marching:
		if _follow_path(delta):
			return
		_marching = false
	_locked_target = _choose_target()
	if _locked_target != null:
		_path.clear()
		var to := _locked_target.global_position - global_position
		var spot := _attack_spot(_locked_target)
		var held: bool = _locked_target._engaged_hero == self
		if to.length() <= MELEE_RANGE and (held or global_position.distance_to(spot) < 8.0):
			_anim.set_dir(EnemyBase._vec_to_dir(to))
			_anim.play(true)
			_anim.tick(delta)
			_make_room(to)
		else:
			_move_toward(spot, delta)
			_anim.play()
			_anim.tick(delta)
		return
	if _path.is_empty() and global_position.distance_to(post) > WAYPOINT_DIST:
		_set_destination(post)
	if not _follow_path(delta):
		_anim.stop()
		_anim.set_dir(look)
		_anim._sprite.texture = _idle[look]   ## parado, virado para onde a formação olha

## Anda pelo caminho; false = chegou (ou não há caminho).
func _follow_path(delta: float) -> bool:
	while not _path.is_empty() and global_position.distance_to(_path[0]) < (2.0 if _path.size() == 1 else WAYPOINT_DIST):
		_path.pop_front()
	if _path.is_empty():
		return false
	_move_toward(_path[0], delta)
	_check_stuck(delta)
	_anim.play()
	_anim.tick(delta)
	return true

## Cada um no seu inimigo: quem está batendo nele; senão, o mais perto que ninguém pegou; só ajuda
## um colega quando não sobra inimigo livre (e larga a ajuda assim que aparece um).
func _choose_target() -> Node2D:
	var attacker := _find_attacker()
	if attacker != null:
		_helping = false
		return attacker
	var best: Node2D = null
	var best_d := INF
	for e in get_tree().get_nodes_in_group("enemies"):
		var d: float = center.distance_to(e.global_position)
		var reach := LEASH
		if is_instance_valid(e._engaged_hero) and e._engaged_hero is Guard and e._engaged_hero.center == center:
			reach += 60.0   ## colega em luta: vale ir um pouco mais longe para ajudar
		if d > reach or not _segment_clear(global_position, e.global_position):
			continue
		if _taken(e):
			d += 1000.0
		if d < best_d:
			best_d = d
			best = e
	_helping = best_d >= 1000.0
	return best

func _taken(e: Node2D) -> bool:
	if is_instance_valid(e._engaged_hero):
		return true
	if e == _locked_target and not _helping:
		return false
	for h in get_tree().get_nodes_in_group("heroes"):
		if h != self and h is Guard and is_instance_valid(h._locked_target) and h._locked_target == e:
			return true
	return false

## Lutando em cima de um colega: vai abrindo espaço, sem sair do alcance do inimigo.
func _make_room(to: Vector2) -> void:
	for h in get_tree().get_nodes_in_group("heroes"):
		if h == self or not h is Guard or h.flank == 0.0 and flank == 0.0:
			continue
		var away: Vector2 = global_position - h.global_position
		if away.length() >= 24.0 or flank == 0.0:
			continue
		var side := away.normalized() if away.length() > 1.0 else Vector2(0, flank)
		if (to - side * 4.0).length() < MELEE_RANGE - 4.0 or side.dot(to) > 0.0:
			velocity = side * 40.0
			move_and_slide()
			return

## De onde este guardião bate: do lado do posto, aberto para o seu flanco (não ficam empilhados).
func _attack_spot(e: Node2D) -> Vector2:
	var back := e.global_position.direction_to(center)
	var p := e.global_position + back * (40.0 if flank == 0.0 else 28.0) + back.orthogonal() * flank * -28.0
	p.y = maxf(p.y, GATEHOUSE_BOTTOM + BODY_RADIUS + 4.0)
	return p

func _on_attack_hit() -> void:
	if is_instance_valid(_locked_target) and global_position.distance_to(_locked_target.global_position) <= MELEE_RANGE:
		_since_combat = 0.0
		_locked_target.take_damage(GUARD_DAMAGE, true)
		Sfx.play("sword_hit", -14.0, 0.15)

func take_damage(amount: float, _from_hero := false) -> void:
	if hp <= 0.0:
		return
	hp -= amount
	_since_combat = 0.0
	if hp <= 0.0:
		remove_from_group("heroes")
		died.emit()
		var t := create_tween()
		t.tween_property(self, "modulate:a", 0.0, 0.5)
		t.tween_callback(queue_free)

func is_up() -> bool:
	return hp > 0.0

func _unhandled_input(_event: InputEvent) -> void:
	pass   ## o clique no mapa é do herói; o guardião só recebe ordem da torre
