extends Control

## Seletor de torre em anel (estilo Kingdom Rush), aberto em volta do slot clicado.
##  - Slot livre: um botão redondo por torre, com o desenho dela e o preço embaixo. Passar
##    o mouse mostra o nome e uma frase curta (`desc`). Sem
##    ouro o botão fica cinza; libera sozinho quando o ouro chega (GameState.gold_changed).
##  - Slot com torre: nome da torre em cima e botão "Vender +N" embaixo.
## O nó fica no mundo, na posição do slot, com scale = 1/zoom (main.gd) para manter o
## tamanho na tela. Fecha ao clicar fora do anel.

const Styles = preload("res://styles.gd")

signal tower_chosen(tower_type, pad)
signal cancelled

## locked = torre planejada, ainda não implementada (não aparece no menu).
const TOWER_DEFS := [
	{"type": "archer",      "label": "Torre de Flecha", "cost": 100,  "locked": false,
	 "desc": "Rápida · fraca no Night King",
	 "script": "res://archer_tower.gd"},
	{"type": "wildfire",    "label": "Fogovivo", "cost": 200, "locked": false,
	 "desc": "Área · lentidão e queimadura",
	 "script": "res://wildfire_tower.gd"},
	{"type": "dragonglass", "label": "Vidro de Dragão", "cost": 300, "locked": false,
	 "desc": "Forte · mata o Night King",
	 "script": "res://dragonglass_tower.gd"},
]

## Limite de torres ao mesmo tempo (pedido do usuário: muitos slots, no máximo 4 torres).
const MAX_TOWERS := 6   ## 4 → 6 (pedido do usuário)

const SELL_REFUND := 0.5   ## vender devolve metade do preço (usuário)

const RING_R   := 78.0     ## raio do anel (em px de tela)
const BTN_D    := 64.0     ## diâmetro dos botões redondos
const CLOSE_R  := RING_R + BTN_D   ## clicar fora disso fecha

var _current_pad = null
var _buttons: Array = []        ## [Button, def, Label do preço]
var _stats: Dictionary = {}     ## type → {damage, range, rate, icon}
var _hover_range := 0.0         ## raio (mundo) do círculo de alcance mostrado no hover
var _info: PanelContainer
var _info_label: Label
var _sell_btn: Button
var _close_btn: Button   ## X embaixo do anel para fechar o menu de compra
var _title: Label

func _ready() -> void:
	visible = false
	## Por cima de tudo: barras de vida (z 50), botão da barricada (z 60), projéteis (z 20).
	z_index = 200
	z_as_relative = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_read_stats()
	_build_ui()
	GameState.gold_changed.connect(_on_gold_changed)

## Lê dano/alcance/cadência e o desenho direto dos scripts das torres (fonte única).
func _read_stats() -> void:
	for d in TOWER_DEFS:
		var t = load(d.script).new()
		_stats[d.type] = {
			"damage": t.DAMAGE, "range": t.RANGE_PX, "rate": t.FIRE_RATE,
			"icon": load(t.icon_path if ResourceLoader.exists(t.icon_path) else t.sprite_path),
			"boss": t.boss_mult,
		}
		t.free()

# ---------------------------------------------------------------------------

func _build_ui() -> void:
	var unlocked := TOWER_DEFS.filter(func(d): return not d.locked)
	var n := unlocked.size()
	for i in n:
		var d: Dictionary = unlocked[i]
		## Espalha os botões no arco de cima do anel (de -150° a -30°).
		var ang := deg_to_rad(-90.0 + (i - (n - 1) / 2.0) * (120.0 / maxf(1.0, n - 1.0) if n > 1 else 0.0))
		var center := Vector2(cos(ang), sin(ang)) * RING_R
		var btn := _round_button(center)
		## Desenho da torre ocupando o botão (recortado na parte desenhada do PNG).
		var tex: Texture2D = _stats[d.type].icon
		var used := tex.get_image().get_used_rect()
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(used)
		var icon := TextureRect.new()
		icon.texture = atlas
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2(8, 6)
		icon.size = Vector2(BTN_D - 16, BTN_D - 14)
		btn.add_child(icon)
		var type_copy: String = d.type
		btn.pressed.connect(_on_tower_btn.bind(type_copy))
		btn.mouse_entered.connect(_on_hover.bind(d))
		btn.mouse_exited.connect(_on_unhover)
		var price := _price_badge(d.cost, center + Vector2(0, BTN_D / 2.0 - 4))
		_buttons.append([btn, d, price])

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 14)
	_title.add_theme_color_override("font_color", Styles.SNOW)
	_title.add_theme_color_override("font_outline_color", Color.BLACK)
	_title.add_theme_constant_override("outline_size", 6)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.size = Vector2(220, 20)
	_title.position = Vector2(-110, -RING_R - 12)
	add_child(_title)

	_sell_btn = _round_button(Vector2(0, RING_R))
	_sell_btn.add_theme_font_size_override("font_size", 12)
	var red := Styles.bordered(Color(0.45, 0.0, 0.0), Styles.GOLD, int(BTN_D / 2.0), 2)
	_sell_btn.add_theme_stylebox_override("normal", red)
	_sell_btn.add_theme_stylebox_override("hover",
		Styles.bordered(Color(0.65, 0.0, 0.0), Styles.GOLD, int(BTN_D / 2.0), 2))
	_sell_btn.add_theme_color_override("font_color", Styles.SNOW)
	_sell_btn.pressed.connect(func(): _on_tower_btn("__remove__"))

	## X para cancelar a compra (embaixo do anel, menor que os botões de torre)
	_close_btn = Button.new()
	var cd := 40.0
	_close_btn.custom_minimum_size = Vector2(cd, cd)
	_close_btn.size = Vector2(cd, cd)
	_close_btn.position = Vector2(0, RING_R) - Vector2(cd, cd) / 2.0
	_close_btn.text = "X"
	_close_btn.add_theme_font_size_override("font_size", 16)
	_close_btn.add_theme_color_override("font_color", Styles.SNOW)
	var ri := int(cd / 2.0)
	_close_btn.add_theme_stylebox_override("normal", Styles.bordered(Color(0.35, 0.05, 0.05), Styles.GOLD, ri, 2))
	_close_btn.add_theme_stylebox_override("hover", Styles.bordered(Color(0.55, 0.08, 0.08), Styles.GOLD.lightened(0.3), ri, 2))
	_close_btn.add_theme_stylebox_override("pressed", Styles.bordered(Color(0.65, 0.1, 0.1), Styles.SNOW, ri, 2))
	_close_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	## sem margem interna: o texto não estica o botão (fica um círculo, não um oval)
	for st in ["normal", "hover", "pressed"]:
		var sb: StyleBox = _close_btn.get_theme_stylebox(st)
		sb.content_margin_left = 0
		sb.content_margin_right = 0
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
	_close_btn.pressed.connect(hide_menu)
	add_child(_close_btn)
	_close_btn.size = Vector2(cd, cd)
	_close_btn.position = Vector2(0, RING_R) - Vector2(cd, cd) / 2.0

	_info = PanelContainer.new()
	_info.add_theme_stylebox_override("panel", Styles.bordered(Styles.NIGHT, Styles.GOLD, 6, 2))
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_label = Label.new()
	_info_label.add_theme_font_size_override("font_size", 12)
	_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_label.add_theme_color_override("font_color", Styles.SNOW)
	_info.add_child(_info_label)
	_info.visible = false
	add_child(_info)

func _round_button(center: Vector2) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(BTN_D, BTN_D)
	btn.size = Vector2(BTN_D, BTN_D)
	btn.position = center - Vector2(BTN_D, BTN_D) / 2.0
	var r := int(BTN_D / 2.0)
	btn.add_theme_stylebox_override("normal",   Styles.bordered(Styles.NIGHT, Styles.GOLD, r, 3))
	btn.add_theme_stylebox_override("hover",    Styles.bordered(Styles.NIGHT.lightened(0.15), Styles.GOLD.lightened(0.3), r, 3))
	btn.add_theme_stylebox_override("pressed",  Styles.bordered(Styles.NIGHT.lightened(0.25), Styles.SNOW, r, 3))
	btn.add_theme_stylebox_override("disabled", Styles.bordered(Color(0.18, 0.18, 0.2), Color(0.35, 0.35, 0.38), r, 3))
	btn.add_theme_stylebox_override("focus",    StyleBoxEmpty.new())
	add_child(btn)
	return btn

func _price_badge(cost: int, center: Vector2) -> Label:
	var l := Label.new()
	l.text = str(cost)
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Styles.NIGHT)
	l.add_theme_stylebox_override("normal", Styles.flat(Styles.GOLD, 8, 2))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(44, 18)
	l.position = center - Vector2(22, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

# ---------------------------------------------------------------------------

func show_at_pad(pad) -> void:
	_current_pad = pad
	_hover_range = 0.0
	_info.visible = false
	var free: bool = pad.is_free()
	for b in _buttons:
		b[0].visible = free
		b[2].visible = free
	_sell_btn.visible = not free
	_close_btn.visible = free
	_title.visible = not free
	if free:
		_refresh_buttons()
	else:
		_title.text = _get_tower_label(pad.tower)
		_sell_btn.text = "Vender\n+%d" % sell_value(pad.tower.tower_type)
	position = pad.global_position
	visible = true
	queue_redraw()

func hide_menu() -> void:
	visible = false
	_current_pad = null
	_hover_range = 0.0
	cancelled.emit()

func _on_gold_changed(_value: int) -> void:
	if visible:
		_refresh_buttons()

func _at_limit() -> bool:
	return _current_pad != null and _current_pad.get_parent().has_method("tower_count") \
		and _current_pad.get_parent().tower_count() >= MAX_TOWERS

func _refresh_buttons() -> void:
	var full := _at_limit()
	_title.visible = full or (_current_pad != null and not _current_pad.is_free())
	if full and _current_pad.is_free():
		_title.text = "Máximo de %d torres" % MAX_TOWERS
	for b in _buttons:
		var can: bool = GameState.gold >= b[1].cost and not full
		b[0].disabled = not can
		b[0].modulate = Color.WHITE if can else Color(0.75, 0.75, 0.8)
		b[2].modulate = Color.WHITE if can else Color(0.7, 0.7, 0.7)

func _on_hover(d: Dictionary) -> void:
	## Texto curto: nome + uma frase (pedido do usuário; os números ficam no CLAUDE.md).
	var txt: String = "%s\n%s" % [d.label, d.get("desc", "")]
	_info_label.text = txt
	_info.reset_size()
	var sz := _info.get_combined_minimum_size()
	_info.position = Vector2(-sz.x / 2.0, -RING_R - BTN_D / 2.0 - sz.y - 10)
	_info.visible = true

func _on_unhover() -> void:
	_info.visible = false
	_hover_range = 0.0
	queue_redraw()

func _draw() -> void:
	## Anel em volta do slot.
	draw_arc(Vector2.ZERO, RING_R, 0.0, TAU, 64, Color(0.0, 0.0, 0.0, 0.35), 10.0)
	draw_arc(Vector2.ZERO, RING_R, 0.0, TAU, 64, Color(Styles.GOLD, 0.8), 2.0)

# ---------------------------------------------------------------------------

func get_cost(tower_type: String) -> int:
	for t in TOWER_DEFS:
		if t.type == tower_type:
			return t.cost
	return 0

func sell_value(tower_type: String) -> int:
	return int(get_cost(tower_type) * SELL_REFUND)

func _get_tower_label(tower: Node2D) -> String:
	if tower == null or not tower.get("tower_type"):
		return TOWER_DEFS[0].label
	for t in TOWER_DEFS:
		if t.type == tower.tower_type:
			return t.label
	return TOWER_DEFS[0].label

func _on_tower_btn(tower_type: String) -> void:
	if _current_pad == null:
		return
	var pad = _current_pad
	hide_menu()
	tower_chosen.emit(tower_type, pad)

func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if get_local_mouse_position().length() > CLOSE_R:
				hide_menu()
