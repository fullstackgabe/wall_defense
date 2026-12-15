class_name Barricade
extends Node2D

## Barricada de estacas na estrada do meio do pátio: o Night King (caminho C) para e
## quebra antes de seguir. Quebrada, fica quebrada até o fim da partida (não dá para
## reconstruir — decisão do usuário; volta só quando a partida recomeça).

const _HpBar = preload("res://hp_bar.gd")

const MAX_HP       := 300.0
const WIDTH_PX     := 100.0    ## largura no mundo: fecha a estrada (56 px) e vaza um pouco; fica na frente das torres do pátio (y-sort)
const BLOCK_RANGE  := 34.0     ## o inimigo para a essa distância e começa a bater

var hp: float = MAX_HP
var _snow: Sprite2D
var texture: Texture2D = null   ## opcional: outra arte (definir antes do add_child)
var _shadow_w := 0.0   ## largura da sombra no chão (= largura do desenho)
var _sprite: Sprite2D
var _bar: Node2D
var _body_shape: CollisionShape2D   ## colisão física (camada 1, a mesma da Muralha): o Jon não atravessa

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("barricades")
	_sprite = Sprite2D.new()
	_sprite.texture = texture if texture != null else load("res://props/barricade.png")
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	## Escala pela parte desenhada e apoia a base no nó (o nó fica no chão da estrada).
	var used := _sprite.texture.get_image().get_used_rect()
	var k := WIDTH_PX / float(used.size.x)
	_sprite.scale = Vector2.ONE * k
	var tex := Vector2(_sprite.texture.get_size())
	_sprite.position = Vector2(
		-(used.position.x + used.size.x / 2.0 - tex.x / 2.0) * k,
		-(used.end.y - tex.y / 2.0) * k)
	_shadow_w = float(used.size.x) * k
	add_child(_sprite)
	## monte de neve no pé, desenhado na resolução do fundo do mapa (1 px = 4 px do mundo)
	## para ficar igual à neve do chão (pedido do usuário)
	var snow := Sprite2D.new()
	snow.texture = load("res://props/barricade_snow.png")
	snow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	snow.scale = Vector2.ONE * 2.0
	snow.position = Vector2(0, -float(snow.texture.get_height()) * 2.0 / 2.0 + 4.0)   ## faixinha bem fina no pé das estacas
	add_child(snow)
	_snow = snow
	_build_collision()
	_bar = _HpBar.new(func(): return hp / MAX_HP, -float(used.size.y) * k - 8.0)
	add_child(_bar)
	_set_broken(false)

## Sombra no chão, atrás e um pouco para a direita: faz a barricada parecer em pé
## (sem ela, a arte de frente parece pintada na estrada).
func _draw() -> void:
	return   ## sem sombra (usuário: "essa sombra tá ridícula")
	if not is_up() or _shadow_w <= 0.0:
		return
	var c := Color(0.0, 0.02, 0.08, 0.35)
	var pts := PackedVector2Array()
	var rx := _shadow_w * 0.58
	var ry := 9.0
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(Vector2(6.0 + cos(a) * rx, -3.0 + sin(a) * ry))
	draw_colored_polygon(pts, c)

## Faixa sólida no pé da barricada, na largura do desenho. O Jon (CharacterBody2D, mask 1)
## esbarra e desliza para as pontas. Os inimigos não usam física: o Night King para pelo
## BLOCK_RANGE e quebra.
func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask  = 0
	_body_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(_shadow_w * 0.92, 16.0)
	_body_shape.shape = rect
	_body_shape.position = Vector2(0.0, -6.0)
	body.add_child(_body_shape)
	add_child(body)

## true enquanto está de pé (bloqueia o caminho).
func is_up() -> bool:
	return hp > 0.0

func take_damage(amount: float) -> void:
	if not is_up():
		return
	hp = maxf(0.0, hp - amount)
	if hp <= 0.0:
		Sfx.play("barricade_break", 0.0, 0.0)
		_set_broken(true)

func _set_broken(broken: bool) -> void:
	queue_redraw()
	if _body_shape:
		_body_shape.set_deferred("disabled", broken)   ## quebrada: todo mundo passa
	_sprite.visible = not broken
	if _snow:
		_snow.visible = not broken   ## quebrada: some a neve do pé também (chão limpo)
	_bar.visible    = not broken
