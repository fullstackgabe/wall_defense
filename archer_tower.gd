class_name ArcherTower
extends Node2D

const _Projectile = preload("res://projectile.gd")

## Valores da torre — variáveis para as subclasses (ex.: DragonglassTower) trocarem no _init().
var tower_type: String = "archer"
var DAMAGE:    float = 9.0
var RANGE_PX:  float = 300.0
var FIRE_RATE: float = 1.1
var TOWER_HEIGHT_PX: float = 148.0   ## altura da torre desenhada, no mundo (arte de 57 px a 2,6×; quase a altura da Muralha)
var ARROW_TOP_DY:    float = 12.0    ## o projétil nasce um pouco abaixo do topo (a balista)
var sprite_path:     String = "res://characters/archer_tower/stopped.png"
var proj_texture:    String = "res://projectiles/arrow.png"
var proj_angle:      float  = 0.75 * PI   ## para onde a ponta aponta no PNG (flecha: diagonal para baixo-esquerda)
var proj_speed:      float  = 480.0
var proj_px:         float  = 34.0
var boss_mult:       float  = 0.15        ## flecha comum quase não fere o Night King (30%); o vidro de dragão usa 2,0
## Balista que gira para o alvo (8 PNGs <dir>.png na pasta). "" = torre sem balista.
var turret_folder:   String  = "res://characters/archer_tower/ballista/"
var turret_scale:    float   = 0.8                  ## em relação à escala da torre
var mount_px:        Vector2 = Vector2(40, 30)      ## suporte de ferro no PNG da torre (80×80)
var turret_pivot_px: Vector2 = Vector2(21, 32)      ## base da balista no PNG dela (42×42)
## Alternativa à balista: um sprite fixo no suporte (ex.: o cristal da torre de magia),
## apoiado pela base. As duas torres usam o mesmo corpo; só muda o que vai em cima.
var top_sprite_path: String = ""
var top_sprite_drop: float  = 0.0   ## px de arte que o sprite do topo desce abaixo do suporte (partes na frente das ameias)
var icon_path:       String = "res://characters/archer_tower/icon.png"   ## ícone do menu (corpo + topo)

const _DIRS8 := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
var _turret: Sprite2D
var _turret_tex: Dictionary = {}
var _turret_dir: String = "north"   ## posição padrão: virada para a floresta

var _fire_timer:       float  = 0.0
var _enemies_in_range: Array  = []
var _show_range:       bool   = false
var _sprite:           Sprite2D

# ---------------------------------------------------------------------------

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_sprite()
	_build_range_area()

func _build_sprite() -> void:
	var path := sprite_path
	if not ResourceLoader.exists(path):
		return
	_sprite = Sprite2D.new()
	_sprite.texture = load(path)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	## Escala pela parte desenhada do PNG (a arte pode ocupar só o miolo do canvas):
	## a torre visível fica com TOWER_HEIGHT_PX de altura e a base apoiada no slot.
	var used := _sprite.texture.get_image().get_used_rect()
	var k := TOWER_HEIGHT_PX / float(used.size.y)
	_sprite.scale = Vector2.ONE * k
	var tex_size := Vector2(_sprite.texture.get_size())
	var used_bottom := float(used.end.y) - tex_size.y / 2.0          # base da arte, rel. ao centro
	var used_center_x := float(used.position.x + used.size.x / 2.0) - tex_size.x / 2.0
	_sprite.position = Vector2(-used_center_x * k, 12.0 - used_bottom * k)
	add_child(_sprite)
	_build_turret(k, tex_size)

func _build_turret(k: float, tex_size: Vector2) -> void:
	if top_sprite_path != "":
		_build_top_sprite(k, tex_size)
		return
	if turret_folder == "":
		return
	for d in _DIRS8:
		var p: String = turret_folder + d + ".png"
		if ResourceLoader.exists(p):
			_turret_tex[d] = load(p)
	if not _turret_tex.has(_turret_dir):
		return
	_turret = Sprite2D.new()
	_turret.texture = _turret_tex[_turret_dir]
	_turret.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tk := k * turret_scale
	_turret.scale = Vector2.ONE * tk
	var t_size := Vector2(_turret.texture.get_size())
	var mount := _sprite.position + (mount_px - tex_size / 2.0) * k
	_turret.position = mount - (turret_pivot_px - t_size / 2.0) * tk
	add_child(_turret)

## Sprite fixo no topo (cristal): base centralizada no suporte, na escala da torre.
func _build_top_sprite(k: float, tex_size: Vector2) -> void:
	if not ResourceLoader.exists(top_sprite_path):
		return
	_turret = Sprite2D.new()
	_turret.texture = load(top_sprite_path)
	_turret.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tk := k * turret_scale
	_turret.scale = Vector2.ONE * tk
	var t_size := Vector2(_turret.texture.get_size())
	var mount := _sprite.position + (mount_px - tex_size / 2.0) * k
	_turret.position = mount + Vector2(0.0, -(t_size.y / 2.0 - 1.0 - top_sprite_drop) * tk)
	add_child(_turret)

## Vira a balista para a direção (das 8) mais próxima do alvo.
func _aim(target: Node2D) -> void:
	if _turret == null or _turret_tex.size() < 2:
		return
	var aim: Vector2 = target.body_center() if target.has_method("body_center") else target.global_position
	var ang := (aim - _turret.global_position).angle()
	var idx := posmod(int(round(ang / (PI / 4.0))), 8)
	var d: String = _DIRS8[idx]
	if d != _turret_dir and _turret_tex.has(d):
		_turret_dir = d
		_turret.texture = _turret_tex[d]

func _build_range_area() -> void:
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask  = 8
	area.monitoring      = true
	area.input_pickable  = true
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RANGE_PX
	shape.shape = circle
	area.add_child(shape)
	add_child(area)
	area.area_entered.connect(_on_enemy_entered)
	area.area_exited.connect(_on_enemy_exited)
	area.mouse_entered.connect(func(): _show_range = true; queue_redraw())
	area.mouse_exited.connect(func(): _show_range = false; queue_redraw())

# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_enemies_in_range = _enemies_in_range.filter(func(e): return is_instance_valid(e))

	var target := _pick_target()
	if target != null:
		_aim(target)       ## a balista acompanha o alvo mesmo entre um tiro e outro
	_fire_timer += delta
	if _fire_timer < FIRE_RATE:
		return
	if target == null:
		return
	_fire_timer = 0.0
	_shoot(target)

## Mira no inimigo mais à frente no caminho: o que tem menos distância até a saída.
func _pick_target() -> Node2D:
	var best: Node2D  = null
	var best_rest: float = INF
	for e in _enemies_in_range:
		if is_instance_valid(e):
			var rest: float = e.get_remaining()
			if rest < best_rest:
				best_rest = rest
				best = e
	return best

## true se a posição (global) cai num pixel visível do sprite da torre.
func hit_test(global_pos: Vector2) -> bool:
	return _sprite != null and _sprite.is_pixel_opaque(_sprite.to_local(global_pos))

func _shoot(target: Node2D) -> void:
	var proj = _Projectile.new()
	proj.texture_path = proj_texture
	proj.angle_offset = proj_angle
	proj.size_px      = proj_px
	get_parent().get_parent().add_child(proj)
	## Sai do alto da torre (topo da arte = 12 − TOWER_HEIGHT_PX; ARROW_TOP_DY abaixo dele).
	if _turret != null:
		proj.global_position = _turret.global_position      ## sai da balista
	else:
		proj.global_position = global_position + Vector2(0, 12.0 - TOWER_HEIGHT_PX + ARROW_TOP_DY)
	var dmg := DAMAGE * (boss_mult if target is NightKing else 1.0)
	proj.setup(target, dmg, proj_speed)
	Sfx.play("arrow_shoot", -8.0)   ## som de torre de volta (usuário 14/12)

# ---------------------------------------------------------------------------

func _on_enemy_entered(area: Area2D) -> void:
	var e := area.get_parent()
	if e.is_in_group("enemies") and not _enemies_in_range.has(e):
		_enemies_in_range.append(e)

func _on_enemy_exited(area: Area2D) -> void:
	_enemies_in_range.erase(area.get_parent())

func _draw() -> void:
	if _show_range:
		draw_arc(Vector2.ZERO, RANGE_PX, 0.0, TAU, 64, Color(0.2, 0.4, 0.9, 0.45), 1.5)
		draw_circle(Vector2.ZERO, RANGE_PX, Color(0.2, 0.4, 0.9, 0.08))
