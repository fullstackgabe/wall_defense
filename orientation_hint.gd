extends CanvasLayer
## Autoload `OrientationHint`: no celular em pé (janela mais alta que larga), cobre a tela com
## "Gire o aparelho" e pausa; deitou, some e despausa. O jogo é 1280×720 (stretch canvas_items,
## aspect expand), então em pé ficaria minúsculo. No PC nunca aparece.

var _overlay: ColorRect
var _paused_by_me := false

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay = ColorRect.new()
	_overlay.color = Color(0.06, 0.05, 0.04, 0.96)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	add_child(_overlay)
	var lbl := Label.new()
	lbl.text = "Gire o aparelho\npara jogar deitado"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.add_theme_font_size_override("font_size", 64)
	lbl.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	_overlay.add_child(lbl)
	get_tree().root.size_changed.connect(_check)
	_check()

func _check() -> void:
	var s := DisplayServer.window_get_size()
	var portrait := DisplayServer.is_touchscreen_available() and s.y > s.x
	if portrait == _overlay.visible:
		return
	_overlay.visible = portrait
	if portrait and not get_tree().paused:
		get_tree().paused = true
		_paused_by_me = true
	elif not portrait and _paused_by_me:
		get_tree().paused = false
		_paused_by_me = false
