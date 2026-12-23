class_name Styles

# Paleta temática Wall Defense (Game of Thrones)
const NIGHT  := Color(0.039, 0.086, 0.157)  # #0A1628 — fundo de UI, tela de título
const ICE    := Color(0.722, 0.831, 0.910)  # #B8D4E8 — tiles da Muralha, fundos claros
const GOLD   := Color(0.784, 0.659, 0.294)  # #C8A84B — ouro, botões, bordas
const BLOOD  := Color(0.545, 0.000, 0.000)  # #8B0000 — dano, game over
const SNOW   := Color(0.910, 0.937, 0.961)  # #E8EFF5 — texto principal

static func flat(color: Color, radius := 6, padding := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_content_margin_all(padding)
	s.corner_radius_top_left     = radius
	s.corner_radius_top_right    = radius
	s.corner_radius_bottom_left  = radius
	s.corner_radius_bottom_right = radius
	return s

static func bordered(bg: Color, border: Color, radius := 8, border_px := 3) -> StyleBoxFlat:
	var s := flat(bg, radius)
	s.border_color        = border
	s.border_width_top    = border_px
	s.border_width_bottom = border_px
	s.border_width_left   = border_px
	s.border_width_right  = border_px
	return s

## Botão de gelo com neve em cima (`tools/ice_button.py`), 252×72. `text_size` = tamanho da letra.
const ICE_BUTTON := Vector2(252, 72)
static func ice_button(btn: Button, text_size := 22) -> void:
	btn.custom_minimum_size = ICE_BUTTON
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", text_size)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxTexture.new()
		box.texture = preload("res://ui/ice_button_hover.png") if state in ["hover", "pressed"] else preload("res://ui/ice_button.png")
		box.content_margin_top = 12.0   ## a neve ocupa o alto: o texto fica no meio do bloco
		if state == "disabled":
			box.modulate_color = Color(0.5, 0.56, 0.64)
		btn.add_theme_stylebox_override(state, box)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		btn.add_theme_color_override(state, NIGHT)

## Telas desenhadas em 1280×720 ficam centralizadas quando a janela é mais larga/alta (aspect expand);
## `bg` (fundo escuro) estica até as bordas. `center_y` false = mantém a altura (botões do topo).
static func fit_canvas(canvas: CanvasLayer, bg: Control = null, center_y := true) -> void:
	var vp := canvas.get_viewport()
	var fit := func() -> void:
		var view := vp.get_visible_rect().size
		var off := ((view - Vector2(1280, 720)) / 2.0).round()
		if not center_y:
			off.y = 0.0
		canvas.offset = off
		if bg:
			bg.position = -off
			bg.size = view
	vp.size_changed.connect(fit)
	canvas.tree_exiting.connect(func() -> void: vp.size_changed.disconnect(fit))
	fit.call()
