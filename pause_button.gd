extends CanvasLayer
## Botão de pausa no meio da lateral direita, só na partida, com o de som logo acima (`Sfx.place_button`):
## para o jogo e oferece continuar ou sair para o menu. Igual ao do Hordas do Deserto (usuário 16/12).
## Também abre e fecha com P, Esc ou Tab.

var _btn: Button
var _modal: Control
var _stay: Button

func _ready() -> void:
	layer = 45   ## acima do HUD
	process_mode = Node.PROCESS_MODE_ALWAYS
	_btn = Button.new()
	_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn.focus_mode = Control.FOCUS_NONE
	_btn.size = Vector2(48, 48)
	_btn.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_btn.offset_left = -60.0; _btn.offset_right = -12.0
	_btn.offset_top = 6.0;  _btn.offset_bottom = 54.0
	var over := Styles.flat(Color(0, 0, 0, 0.75), 24, 0)
	_btn.add_theme_stylebox_override("normal", Styles.flat(Color(0, 0, 0, 0.6), 24, 0))
	_btn.add_theme_stylebox_override("hover", over)
	_btn.add_theme_stylebox_override("pressed", over)
	_btn.draw.connect(func() -> void:
		for x in [15, 27]:
			_btn.draw_rect(Rect2(x, 13, 6, 22), Color(1, 0.95, 0.8)))
	_btn.pressed.connect(_open.bind(false))
	add_child(_btn)
	Sfx.place_button(true)

func _exit_tree() -> void:
	Sfx.place_button(false)
	Sfx.show_button(true)

func _process(_delta: float) -> void:
	_btn.visible = not get_tree().paused   ## some na pausa e no fim de jogo
	Sfx.show_button(_btn.visible)

## Em `_input`: no `_unhandled_input` a interface às vezes engolia o Tab (troca de foco).
func _input(event: InputEvent) -> void:
	var toggle: bool = (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_P, KEY_ESCAPE, KEY_TAB])
	if _modal:
		if toggle or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_close()
		elif get_viewport().gui_get_focus_owner() == null and (event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down")):
			get_viewport().set_input_as_handled()
			_stay.grab_focus()
	elif toggle and not get_tree().paused:
		get_viewport().set_input_as_handled()
		_open(true)

## `by_keys`: aberto por teclado já marca "Continuar o jogo"; por mouse ou toque, nada marcado.
func _open(by_keys: bool) -> void:
	if _modal or get_tree().paused:
		return
	get_tree().paused = true
	_modal = ColorRect.new()
	_modal.color = Color(0, 0, 0, 0.65)
	_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_modal)
	var box := Panel.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -190.0; box.offset_right = 190.0
	box.offset_top = -135.0;  box.offset_bottom = 135.0
	box.add_theme_stylebox_override("panel", Styles.bordered(Styles.NIGHT, Styles.GOLD, 10, 3))
	_modal.add_child(box)
	var title := Label.new()
	title.text = "JOGO PAUSADO"
	title.position = Vector2(0, 28)
	title.size = Vector2(380, 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Styles.SNOW)
	box.add_child(title)
	_stay = _button(box, "Continuar o jogo", 100, Color(0.16, 0.27, 0.42), _close)
	var leave := _button(box, "Sair para o menu", 174, Color(0.6, 0.15, 0.1), _leave)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		_stay.set_focus_neighbor(side, _stay.get_path_to(leave))
		leave.set_focus_neighbor(side, leave.get_path_to(_stay))
	if by_keys:
		_stay.grab_focus()

func _button(parent: Node, text: String, y: float, color: Color, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = Vector2(50, y)
	b.size = Vector2(280, 58)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_stylebox_override("normal", Styles.flat(color, 6))
	b.add_theme_stylebox_override("hover", Styles.flat(color.lightened(0.15), 6))
	b.add_theme_stylebox_override("pressed", Styles.flat(color.darkened(0.2), 6))
	b.add_theme_stylebox_override("focus", Styles.bordered(Color.TRANSPARENT, Color.WHITE, 6, 3))
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _close() -> void:
	_modal.queue_free()
	_modal = null
	get_tree().paused = false

func _leave() -> void:
	get_tree().paused = false
	GameState.reset()
	get_tree().change_scene_to_file("res://title_screen.tscn")
