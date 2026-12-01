class_name Barricade
extends Node2D

## Barricada de estacas na estrada do meio do pátio: o Night King (caminho C) para e
## quebra antes de seguir. Quebrada, mostra o botão "Reconstruir" (paga ouro, libera em
## tempo real quando o ouro chega).

const _HpBar = preload("res://hp_bar.gd")
const Styles = preload("res://styles.gd")

const MAX_HP       := 300.0
const REBUILD_COST := 30
const WIDTH_PX     := 100.0    ## largura no mundo: fecha a estrada (56 px) e vaza um pouco; fica na frente das torres do pátio (y-sort)
const BLOCK_RANGE  := 34.0     ## o inimigo para a essa distância e começa a bater

var hp: float = MAX_HP
var texture: Texture2D = null   ## opcional: outra arte (definir antes do add_child)
var _shadow_w := 0.0   ## largura da sombra no chão (= largura do desenho)
var _sprite: Sprite2D
var _bar: Node2D
var _btn: Button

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
	_bar = _HpBar.new(func(): return hp / MAX_HP, -float(used.size.y) * k - 8.0)
	add_child(_bar)
	_build_button()
	GameState.gold_changed.connect(func(_v): _refresh_button())
	_set_broken(false)

func _build_button() -> void:
	_btn = Button.new()
	_btn.text = "Reconstruir · %d" % REBUILD_COST
	_btn.add_theme_font_size_override("font_size", 14)
	Styles.gold_button(_btn, Styles.GOLD.darkened(0.2), Styles.GOLD)
	_btn.add_theme_stylebox_override("disabled", Styles.flat(Styles.GOLD.darkened(0.6), 6))
	_btn.add_theme_color_override("font_color", Styles.NIGHT)
	_btn.add_theme_color_override("font_disabled_color", Styles.NIGHT.lightened(0.3))
	_btn.custom_minimum_size = Vector2(150, 30)
	_btn.size = Vector2(150, 30)
	_btn.position = Vector2(-75, -50)
	_btn.z_index = 40
	_btn.pressed.connect(_on_rebuild)
	add_child(_btn)

## Sombra no chão, atrás e um pouco para a direita: faz a barricada parecer em pé
## (sem ela, a arte de frente parece pintada na estrada).
func _draw() -> void:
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

## true enquanto está de pé (bloqueia o caminho).
func is_up() -> bool:
	return hp > 0.0

func take_damage(amount: float) -> void:
	if not is_up():
		return
	hp = maxf(0.0, hp - amount)
	if hp <= 0.0:
		_set_broken(true)

func _set_broken(broken: bool) -> void:
	queue_redraw()
	_sprite.visible = not broken
	_bar.visible    = not broken
	_btn.visible    = broken
	_refresh_button()

func _refresh_button() -> void:
	if _btn:
		_btn.disabled = GameState.gold < REBUILD_COST

func _on_rebuild() -> void:
	if is_up() or not GameState.spend_gold(REBUILD_COST):
		return
	hp = MAX_HP
	_set_broken(false)
