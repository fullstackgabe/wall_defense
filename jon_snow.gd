class_name JonSnow
extends CharacterBody2D

const _SpriteAnimator = preload("res://sprite_animator.gd")
const _HpBar          = preload("res://hp_bar.gd")

## Melee hero. Auto-chases nearby enemies and attacks them.
## Click to select, click map to reposition.

## Limites da muralha (devem bater com map.gd — WALL_ROW 10–13, GATE_COL=18, GATE_WIDTH=4)
const WALL_Y_TOP   := 10 * 40        ## 400
const WALL_Y_BOT   := 560.0          ## base da arte da muralha (Map.WALL_SOLID_BOTTOM)
const HOLE_X_LEFT  := 782.0          ## Map.GATE_OPEN_X0 (o corpo do Jon inteiro cabe no arco)
const HOLE_X_RIGHT := 820.0          ## Map.GATE_OPEN_X1
const HOLE_X_MID   := (HOLE_X_LEFT + HOLE_X_RIGHT) / 2.0  ## 800
## Retângulos sólidos de verdade (iguais aos StaticBody2D do Map._build_wall_collision): a muralha
## e as laterais da guarita, que descem até 576 e são 16 px mais largas. O caminho usava só a
## muralha "antiga" (até 560) e o Jon esbarrava na quina da guarita e ficava andando na parede
## (usuário 14/12). Manter em sincronia com o map.gd.
const GATEHOUSE_BOTTOM := 576.0
const SOLID_RECTS := [
	Rect2(0, 400, 720, 160), Rect2(880, 400, 720, 160),
	Rect2(704, 400, 78, 176), Rect2(820, 400, 76, 176),
]
const STUCK_TIME := 0.5

const MOVE_SPEED    := 80.0
const MELEE_RANGE   := 64.0      ## igual ao EnemyBase.MELEE_RANGE: alcança quem o ataca
const BODY_RADIUS   := 12.0
const CHASE_RANGE   := 100.0     ## só vai atrás de inimigo a até 100 px (era 160; pedido do usuário)
const ATTACK_DAMAGE := 15.0   ## 11 → 18 → 14 → 16 → 15 (equilíbrio 01/12/2026)
const FIRE_SWORD_MULT  := 1.5   ## espada de fogo: dano × 1,5 em todos…
const FIRE_SWORD_GIANT := 4.0   ## …e × 4 no caveirão (que é quase imune às torres)
const _SoftFire = preload("res://soft_fire.gd")
const MAX_HP        := 260.0  ## 200 → 300 → 250 → 280 → 260
const REGEN_DELAY   := 4.0       ## s sem LEVAR dano para começar a recuperar vida (andando, parado ou batendo)
const REGEN_RATE    := 0.03      ## fração da vida máxima por segundo fora de combate (era 0,04)
const SEL_COLOR     := Color(0.3, 0.8, 1.0, 0.55)
const WAYPOINT_DIST := 6.0

var hp: float              = MAX_HP
var _selected: bool        = false
var _locked_target: Node2D = null
var _since_combat := 0.0          ## s desde o último dano recebido
var _anim
var _dir: String  = "south"
var _path: Array  = []
var _dest := Vector2.ZERO
var _stuck_t := 0.0
var _replanned := false
var _last_pos := Vector2.ZERO

# ---------------------------------------------------------------------------

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 0
	collision_mask  = 1   ## colide com camada 1 (muralha)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = BODY_RADIUS
	shape.shape = circle
	add_child(shape)

	add_to_group("heroes")
	_anim = _SpriteAnimator.new()
	add_child(_anim)
	_anim.setup("jon_snow", 123.0)   ## 80 ficava pequeno demais (pedido do usuário, 26/10/2026)
	_anim.attack_hit.connect(_on_attack_hit)
	var bar := _HpBar.new(func(): return hp / MAX_HP, _anim.head_y - 8.0)
	bar.color_full = Color(0.1, 0.7, 0.9)
	bar.low_below  = 0.3
	add_child(bar)

# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if hp <= 0.0:
		return

	## Recupera vida quando fica um tempo fora de combate
	_since_combat += delta
	if _since_combat >= REGEN_DELAY and hp < MAX_HP:
		hp = minf(MAX_HP, hp + MAX_HP * REGEN_RATE * delta)

	## Quem está batendo nele tem prioridade; senão, o inimigo mais próximo
	var attacker := _find_attacker()
	if attacker != null:
		_locked_target = attacker
	elif not is_instance_valid(_locked_target) or \
	   global_position.distance_to(_locked_target.global_position) > CHASE_RANGE:
		_locked_target = _find_nearest_enemy()

	## Se tem waypoints manuais pendentes, segue eles
	if not _path.is_empty():
		var next: Vector2 = _path[0]
		if global_position.distance_to(next) < WAYPOINT_DIST:
			_path.pop_front()
			if _path.is_empty():
				velocity = Vector2.ZERO
				move_and_slide()
				_anim.stop()
				queue_redraw()
				return
		_move_toward(_path[0] if not _path.is_empty() else next, delta)
		_check_stuck(delta)
		_anim.play()
		_anim.tick(delta)
		queue_redraw()
		return

	## Sem destino manual — persegue inimigo
	if is_instance_valid(_locked_target):
		var dist := global_position.distance_to(_locked_target.global_position)
		if dist <= MELEE_RANGE:
			_dir = _vec_to_dir((_locked_target.global_position - global_position).normalized())
			_anim.set_dir(_dir)
			_anim.play(true)
			_anim.tick(delta)
			velocity = Vector2.ZERO
			move_and_slide()
		else:
			var chase_path := _compute_path(_locked_target.global_position)
			while chase_path.size() > 1 and global_position.distance_to(chase_path[0]) < WAYPOINT_DIST:
				chase_path.pop_front()   # já está no waypoint (ex.: na boca do portão)
			if not chase_path.is_empty():
				_move_toward(chase_path[0], delta)
			_anim.play()
			_anim.tick(delta)
	else:
		velocity = Vector2.ZERO
		move_and_slide()
		_anim.stop()

	queue_redraw()

# ---------------------------------------------------------------------------
# Movimento com física

func _move_toward(pos: Vector2, delta: float) -> void:
	var to := pos - global_position
	if to.length() > 0.1:
		_dir = _vec_to_dir(to.normalized())
		## no último trecho não passa do ponto (senão, com passo grande, fica indo e voltando em volta dele)
		velocity = to.normalized() * minf(MOVE_SPEED, to.length() / maxf(delta, 0.0001))
	else:
		velocity = Vector2.ZERO
	_anim.set_dir(_dir)
	move_and_slide()

# ---------------------------------------------------------------------------
# Pathfinding — contorna a muralha pelo buraco

func _set_destination(dest: Vector2) -> void:
	## Ignora cliques dentro da parte sólida da muralha (fora do buraco)
	var in_wall := dest.y >= WALL_Y_TOP and dest.y <= WALL_Y_BOT
	var in_hole := dest.x >= HOLE_X_LEFT and dest.x <= HOLE_X_RIGHT
	if in_wall and not in_hole:
		return
	dest = _free_point(dest)
	_dest = dest
	_replanned = false
	_stuck_t = 0.0
	_last_pos = global_position
	_path = _compute_path(dest)

## Empacou (quase não saiu do lugar por STUCK_TIME): recalcula o caminho uma vez;
## se empacar de novo, desiste do destino em vez de ficar andando contra a parede.
func _check_stuck(delta: float) -> void:
	if global_position.distance_to(_last_pos) > MOVE_SPEED * delta * 0.25:
		_stuck_t = 0.0
	else:
		_stuck_t += delta
	_last_pos = global_position
	if _stuck_t < STUCK_TIME:
		return
	_stuck_t = 0.0
	if not _replanned:
		_replanned = true
		_path = _compute_path(_dest)
	else:
		_path.clear()
		velocity = Vector2.ZERO
		_anim.stop()

## Dentro do vão do portão (entre as laterais da guarita).
static func _in_hole(p: Vector2) -> bool:
	return p.x > HOLE_X_LEFT - 2.0 and p.x < HOLE_X_RIGHT + 2.0 and p.y < GATEHOUSE_BOTTOM + BODY_RADIUS and p.y > WALL_Y_TOP - BODY_RADIUS

## true se o ponto (com o raio do corpo) cai em pedra sólida.
static func _in_solid(p: Vector2, pad: float = BODY_RADIUS) -> bool:
	for r in SOLID_RECTS:
		if r.grow(pad).has_point(p):
			return true
	return false

## Destino dentro da pedra (ex.: logo abaixo da guarita) vira o ponto livre mais perto embaixo/em cima.
static func _free_point(p: Vector2) -> Vector2:
	for r in SOLID_RECTS:
		var g: Rect2 = r.grow(BODY_RADIUS + 2.0)
		if g.has_point(p):
			p.y = g.end.y + 1.0 if p.y > r.get_center().y else g.position.y - 1.0
	return p

## Caminho até o destino, contornando barricadas de pé (o Jon tem colisão com elas).
func _compute_path(dest: Vector2) -> Array:
	return _detour_barricades(global_position, _compute_path_raw(dest))

## Se um trecho do caminho atravessa uma barricada de pé, troca por dois pontos que
## passam pela ponta mais perto (acima e abaixo dela).
func _detour_barricades(start: Vector2, path: Array) -> Array:
	var out: Array = []
	var prev := start
	for p in path:
		for b in get_tree().get_nodes_in_group("barricades"):
			if not (is_instance_valid(b) and b.is_up()):
				continue
			var half: float = b._shadow_w * 0.46 + BODY_RADIUS + 8.0
			var by: float = b.global_position.y - 6.0
			var bx: float = b.global_position.x
			if (prev.y - by) * (p.y - by) >= 0.0:
				continue                       ## não cruza a linha da barricada
			var t: float = (by - prev.y) / (p.y - prev.y)
			var cx: float = prev.x + (p.x - prev.x) * t
			if absf(cx - bx) > half:
				continue                       ## cruza fora dela
			var side_x: float = bx - half if (prev.x + p.x) / 2.0 <= bx else bx + half
			var dir: float = signf(p.y - prev.y)
			out.append(Vector2(side_x, by - dir * 24.0))
			out.append(Vector2(side_x, by + dir * 24.0))
		out.append(p)
		prev = p
	return out

func _compute_path_raw(dest: Vector2) -> Array:
	## Floresta: só anda pelas estradas (o mapa, pai do Jon, conhece o traçado).
	var from_forest := global_position.y < WALL_Y_TOP
	var dest_forest := dest.y < WALL_Y_TOP
	var map := get_parent()
	if (from_forest or dest_forest) and map.has_method("forest_route"):
		var gate_top := Vector2(HOLE_X_MID, WALL_Y_TOP - 4)
		var gate_bot := Vector2(HOLE_X_MID, GATEHOUSE_BOTTOM + BODY_RADIUS + 6.0)
		if from_forest and dest_forest:
			return map.forest_route(global_position, dest)
		if from_forest:
			var out: Array = map.forest_route(global_position, gate_top)
			if dest.y > WALL_Y_BOT:
				out.append(gate_bot)
			out.append(dest)
			return out
		var into: Array = [gate_bot, gate_top] if global_position.y > WALL_Y_BOT else [gate_top]
		return into + map.forest_route(gate_top, dest)

	## Caminho reto livre (ex.: os dois dentro do buraco) — vai direto.
	## Sem isso, perto da borda da muralha ele alternava entre a rota pelo
	## buraco e a rota direta a cada frame e ficava tremendo no lugar.
	if _segment_clear(global_position, dest):
		return [dest]

	var from_y := global_position.y
	var dest_y := dest.y

	## Castelo → buraco da muralha: primeiro para embaixo do meio do portão (abaixo da guarita),
	## depois sobe reto pelo vão. Do buraco para o castelo, o contrário.
	var low_y := GATEHOUSE_BOTTOM + BODY_RADIUS + 6.0
	var below := Vector2(HOLE_X_MID, low_y)
	var from_hole := _in_hole(global_position)
	var dest_hole := _in_hole(dest)
	## primeiro sai de perto da pedra: do vão sobe/desce pelo meio; do pátio desce até abaixo da guarita
	var out: Array = []
	if from_hole:
		out = [Vector2(HOLE_X_MID, from_y), below]
	elif from_y < low_y:
		out = [Vector2(global_position.x, low_y)]
	if dest_hole:
		out += [below, dest]
	else:
		if dest_y < low_y:
			out.append(Vector2(dest.x, low_y))
		out.append(dest)
	return out

	return [dest]

## true se o segmento a→b não atravessa a parte sólida da muralha
## (considerando o raio do corpo).
func _segment_clear(a: Vector2, b: Vector2) -> bool:
	var steps := maxi(1, int(a.distance_to(b) / 8.0))
	for i in range(steps + 1):
		var p := a.lerp(b, float(i) / steps)
		if _in_solid(p):
			return false
	return true

# ---------------------------------------------------------------------------

static func _vec_to_dir(v: Vector2) -> String:
	var deg := fmod(rad_to_deg(v.angle()) + 360.0, 360.0)
	if   deg < 22.5  or deg >= 337.5: return "east"
	elif deg < 67.5:                   return "south-east"
	elif deg < 112.5:                  return "south"
	elif deg < 157.5:                  return "south-west"
	elif deg < 202.5:                  return "west"
	elif deg < 247.5:                  return "north-west"
	elif deg < 292.5:                  return "north"
	else:                              return "north-east"

func _find_attacker() -> Node2D:
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.get("_engaged_hero") == self:
			return e
	return null

func _find_nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_dist    := CHASE_RANGE
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var d := global_position.distance_to(e.global_position)
		if d < best_dist:
			best_dist = d
			best = e
	return best

# ---------------------------------------------------------------------------

func _on_attack_hit() -> void:
	if is_instance_valid(_locked_target) and \
	   global_position.distance_to(_locked_target.global_position) <= MELEE_RANGE:
		var dmg := ATTACK_DAMAGE
		if fire_sword:
			dmg *= FIRE_SWORD_GIANT if _locked_target is Giant else FIRE_SWORD_MULT
		var was_giant := _locked_target is Giant
		_locked_target.take_damage(dmg, true)
		## aço batendo; com o poder ativo, golpe com chama (usuário 14/12)
		Sfx.play("sword_hit", -6.0, 0.08)   ## swoosh (Freesound 263595, CC0), com ou sem fogo
		## carrega a espada de fogo: cada golpe do Jon soma 1; matar um caveirão enche tudo
		var killed: bool = not is_instance_valid(_locked_target) or _locked_target.hp <= 0.0
		hit_landed.emit(30 if (was_giant and killed) else 1)

signal hit_landed(charge: int)   ## golpe do Jon acertou (carrega o poder da espada)
var fire_sword := false
var _sword_fire: Node2D   ## sword_fire.gd: segue os pixels da lâmina quadro a quadro

## Upgrade comprado no HUD: a espada pega fogo (chamas laranja na mão da espada).
func enable_fire_sword() -> void:
	if fire_sword:
		return
	fire_sword = true
	_start_fire_loop()   ## lareira crepitando enquanto a espada queima (usuário 14/12)
	_sword_fire = preload("res://sword_fire.gd").new()
	_sword_fire.sprite = _anim._sprite
	add_child(_sword_fire)

func disable_fire_sword() -> void:
	fire_sword = false
	if is_instance_valid(_fire_loop):
		_fire_loop.queue_free()
	_fire_loop = null
	if is_instance_valid(_sword_fire):
		_sword_fire.queue_free()
	_sword_fire = null

var _fire_loop: AudioStreamPlayer = null

## Crepitar de lareira em loop (Freesound 414767, CC0) enquanto a espada está em chamas.
func _start_fire_loop() -> void:
	if is_instance_valid(_fire_loop):
		return
	var s: AudioStreamWAV = (load("res://sfx/sword_fire_loop.wav") as AudioStreamWAV).duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	_fire_loop = AudioStreamPlayer.new()
	_fire_loop.stream = s
	_fire_loop.volume_db = -10.0
	add_child(_fire_loop)
	_fire_loop.play()

func take_damage(amount: float, _from_hero := false) -> void:
	hp -= amount
	_since_combat = 0.0
	queue_redraw()
	if hp <= 0.0:
		Sfx.play("jon_die", -2.0, 0.0)   ## "Male Death Sound" (Freesound 554443, CC0), escolha do usuário 15/12
		queue_free()

# ---------------------------------------------------------------------------
# Input

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return

	var click := get_global_mouse_position()
	## Clique em qualquer lugar do mapa: o Jon vai até lá (não precisa selecionar antes).
	## Exceções: menu de torre aberto, clique num slot/torre (abre o menu) e muralha sólida.
	if _click_is_for_ui(click):
		return
	_set_destination(click)
	get_viewport().set_input_as_handled()

func _click_is_for_ui(click: Vector2) -> bool:
	var main := get_parent().get_parent()
	var menu = main.get_node_or_null("TowerMenu") if main else null
	if menu and menu.visible:
		return true
	var map := get_parent()
	if map.has_method("get_pads"):
		for pad in map.get_pads():
			if absf(click.x - pad.global_position.x) <= 20.0 and absf(click.y - pad.global_position.y) <= 20.0:
				return true
			if pad.tower != null and pad.tower.has_method("hit_test") and pad.tower.hit_test(click):
				return true
	if map.has_method("_on_solid_wall") and map._on_solid_wall(click):
		return true
	return false

# ---------------------------------------------------------------------------
# Draw: selection ring (a barra de vida é o HpBar)

func _draw() -> void:
	if _selected:
		draw_circle(Vector2.ZERO, 24.0, SEL_COLOR)
