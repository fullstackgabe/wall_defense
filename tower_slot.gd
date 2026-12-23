class_name TowerSlot
extends Area2D

const TILE_SIZE  := 40
const PAD_STONE    := Color(0.56, 0.57, 0.6)
const PAD_STONE_DK := Color(0.36, 0.37, 0.41)
const PAD_HOV_RING := Color(1.0, 0.85, 0.30)

var cell: Vector2i = Vector2i(-1, -1)
var tower: Node2D  = null   ## null = free
var _hovered: bool = false
var _ground: Node2D        ## círculo de pedra e sombra: no chão, embaixo de quem passa

signal pad_clicked(pad)

func _ready() -> void:
	_ground = Node2D.new()
	_ground.z_index = -1
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	collision_layer  = 2
	collision_mask   = 0
	monitorable      = false
	monitoring       = false
	input_pickable   = true

	var shape := CollisionShape2D.new()
	var rect  := RectangleShape2D.new()
	rect.size = Vector2(TILE_SIZE - 4, TILE_SIZE - 4)
	if DisplayServer.is_touchscreen_available():
		rect.size *= 1.5   ## celular/tablet: alvo maior para o dedo (14/12/2026)
	shape.shape = rect
	add_child(shape)

	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	input_event.connect(_on_input_event)

func is_free() -> bool:
	return tower == null

## Place a tower node centred on this pad.
func place_tower(t: Node2D) -> void:
	tower = t
	t.position = Vector2.ZERO
	add_child(t)
	_ground.queue_redraw()

## Remove installed tower (for sell / move).
func remove_tower() -> Node2D:
	if tower == null:
		return null
	remove_child(tower)
	var t := tower
	tower = null
	_ground.queue_redraw()
	return t

func _draw_ground() -> void:
	## Plataforma redonda de pedra (estilo Kingdom Rush); dourada no hover.
	if tower != null:
		_ground.draw_circle(Vector2(0, 6), 17.0, Color(0, 0, 0, 0.25))   # sombra da torre
		return
	_ground.draw_circle(Vector2(0, 3), 19.0, Color(0, 0, 0, 0.3))      # sombra
	_ground.draw_circle(Vector2.ZERO, 18.0, PAD_STONE_DK)
	_ground.draw_circle(Vector2.ZERO, 14.5, PAD_STONE)
	_ground.draw_arc(Vector2.ZERO, 18.0, 0.0, TAU, 32, PAD_HOV_RING if _hovered else PAD_STONE_DK.darkened(0.4), 2.0)

func _on_mouse_entered() -> void:
	_hovered = true
	_ground.queue_redraw()

func _on_mouse_exited() -> void:
	_hovered = false
	_ground.queue_redraw()

## O sprite da torre é bem maior que o slot: cliques no corpo da torre
## também abrem o menu (a área física do slot só cobre a base).
func _unhandled_input(event: InputEvent) -> void:
	if tower == null or not tower.has_method("hit_test"):
		return
	if not event is InputEventMouseButton:
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed \
	   and tower.hit_test(to_global(make_input_local(mb).position)):
		pad_clicked.emit(self)
		get_viewport().set_input_as_handled()

func _on_input_event(_viewport: Viewport, event: InputEvent, _idx: int) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			pad_clicked.emit(self)
			get_viewport().set_input_as_handled()
