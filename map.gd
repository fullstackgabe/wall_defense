extends Node2D

const TowerSlot = preload("res://tower_slot.gd")

# ---------------------------------------------------------------------------
# Grid
const TILE_SIZE := 40
const COLS      := 40      ## 1600 px (câmera com zoom 0.8 mostra tudo em 1280×720)
const ROWS      := 22      ## 880 px

# ---------------------------------------------------------------------------
# Zonas (linhas)
const WALL_ROW_START   := 10
const WALL_ROW_END     := 13   ## Muralha de Gelo
## a arte da muralha (e da guarita) desce até ~y 560, um pouco abaixo da linha 13:
## a colisão e o bloqueio de clique vão até aqui (o Jon atravessava a parte de baixo)
const WALL_SOLID_BOTTOM := 560.0
const GATEHOUSE_BOTTOM := 576.0   ## base da peça da guarita (map_fg.json: x 720–880, base 576)

const GATE_COL   := 18          ## Coluna inicial do buraco na muralha (cols 14-17, centro em x=640)
## Vão de verdade do portão (o arco escuro na arte); o resto das 4 colunas é a guarita de pedra.
const GATE_OPEN_X0 := 782.0   ## vão escuro 764–838, menos meia largura do desenho do Jon (~18 px)
const GATE_OPEN_X1 := 820.0
const GATE_WIDTH := 4           ## Largura do buraco em tiles

# ---------------------------------------------------------------------------
# Background
## Fundo ilustrado (PixelLab, 400×224, desenhado ×4).
const BG_PATH := "res://backgrounds/map_bg.png"
## Camada de frente (árvores + portão) recortada do fundo por `tools/build_occluders.py`.
## Cada recorte é um Sprite2D com y-sort: o personagem passa por trás da copa e por
## dentro do túnel em vez de por cima. Refazer o atlas sempre que o fundo mudar.
const FG_PATH      := "res://backgrounds/map_fg.png"
const FG_JSON_PATH := "res://backgrounds/map_fg.json"
## Os personagens ficam no pé (SpriteAnimator.feet_offset), então a base de cada
## recorte entra no y-sort sem deslocamento.
const FG_SORT_OFFSET := 0.0

# ---------------------------------------------------------------------------
# Caminhos (células → convertidas para world em _ready)
## Caminho A: borda esquerda → frente da muralha → lane esquerda do buraco (col 15) → saída
const _PATH_A_CELLS: Array[Vector2i] = [
	Vector2i( 2, 0), Vector2i( 2, 7),   ## desce pela borda esquerda (floresta)
	Vector2i(19, 7),                     ## anda em frente à muralha (→ leste)
	Vector2i(19,13),                     ## desce pelo lado esquerdo do buraco
	Vector2i(19,16), Vector2i( 2,16),    ## vira à esquerda no castelo
	Vector2i( 2,22),                     ## sai pela base
]
## Caminho B: espelho exato do A em torno de x=640px (col 29 ↔ col 2, col 16 ↔ col 15)
const _PATH_B_CELLS: Array[Vector2i] = [
	Vector2i(37, 0), Vector2i(37, 7),   ## desce pela borda direita (floresta)
	Vector2i(20, 7),                     ## anda em frente à muralha (← oeste)
	Vector2i(20,13),                     ## desce pelo lado direito do buraco
	Vector2i(20,16), Vector2i(37,16),    ## vira à direita no castelo
	Vector2i(37,22),                     ## sai pela base
]

## Slots de torre — todos em posição exata (px no mundo), medidos no map_bg.png (×4).
## Duas fileiras de 4 por lado, alinhadas em colunas: x de SLOT_X_LEFT até SLOT_X_RIGHT
## dividido por igual (e o espelho em volta de x = 800).
##  - Fileira da Muralha: no meio da faixa de pedra entre a base da Muralha (y 564) e a
##    estrada (y 632) → y 598. (Antes ficavam em y 540, em cima da faixa escura da base.)
##  - Fileira do pátio: mesmas 4 colunas, a PATIO_INSET da borda de cima (os de fora e de
##    dentro também a PATIO_INSET da lateral). Blocos: esquerdo x 136–764, direito x 836–1464, topo y 692.
const _PAD_CELLS: Array[Vector2i] = []
const PATIO_INSET := 48.0
const SLOT_X_LEFT  := 136.0 + PATIO_INSET          ## 184
const SLOT_X_RIGHT := 764.0 - PATIO_INSET          ## 716
const SLOT_STEP    := (SLOT_X_RIGHT - SLOT_X_LEFT) / 3.0
const WALL_ROW_Y   := 598.0
const PATIO_ROW_Y  := 692.0 + PATIO_INSET          ## 740
## 8 slots em lugares estratégicos (pedido do usuário, 01/12/2026: "4 em cima e 4 embaixo").
## Muralha: 2 perto do portão (todos passam por ali) + 2 mais para fora (alcançam as estradas
## da floresta). Pátio: 2 colados na estrada do meio (barricada e Night King) + 2 nas pontas
## (saída do pátio, última defesa). Sem limite de torres: dá para ocupar todos.
const _PAD_POS: Array[Vector2] = [
	Vector2(SLOT_X_LEFT + SLOT_STEP,        WALL_ROW_Y),  Vector2(SLOT_X_RIGHT,                     WALL_ROW_Y),
	Vector2(1600.0 - SLOT_X_RIGHT,          WALL_ROW_Y),  Vector2(1600.0 - SLOT_X_LEFT - SLOT_STEP, WALL_ROW_Y),
	Vector2(SLOT_X_LEFT,                    PATIO_ROW_Y), Vector2(SLOT_X_RIGHT,                     PATIO_ROW_Y),
	Vector2(1600.0 - SLOT_X_RIGHT,          PATIO_ROW_Y), Vector2(1600.0 - SLOT_X_LEFT,             PATIO_ROW_Y),
]

# ---------------------------------------------------------------------------

var path_a: Array = []
var path_b: Array = []

var _pads: Array = []    ## Array[TowerSlot]

signal pad_clicked(pad)

# ---------------------------------------------------------------------------

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_compute_paths()
	y_sort_enabled = true
	_load_background()
	_build_foreground()
	_build_wall_collision()
	_create_pads()
	_create_barricade()

func _on_solid_wall(pos: Vector2) -> bool:
	var wall_y0 := float(WALL_ROW_START * TILE_SIZE)
	var wall_y1 := WALL_SOLID_BOTTOM
	var hole_x0 := GATE_OPEN_X0
	var hole_x1 := GATE_OPEN_X1
	return pos.y >= wall_y0 and pos.y <= wall_y1 \
	   and not (pos.x >= hole_x0 and pos.x <= hole_x1)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if _on_solid_wall(get_canvas_transform().affine_inverse() * event.position):
			get_viewport().set_input_as_handled()

# ---------------------------------------------------------------------------
# Paths

## O nó do inimigo é o pé e o corpo sobe a partir dele; nas estradas horizontais o pé
## no centro deixava o corpo na beira de cima. Descendo o pé, o corpo fica no meio da faixa.
const PATH_FEET_DY := 14.0
## As duas filas passam pelo portão mais perto do meio: o machado não raspa na moldura do arco.
const GATE_LANE_DX := 8.0

func _compute_paths() -> void:
	for c in _PATH_A_CELLS: path_a.append(cell_to_world(c) + Vector2(GATE_LANE_DX if c.x == 19 else 0.0, PATH_FEET_DY))
	for c in _PATH_B_CELLS: path_b.append(cell_to_world(c) + Vector2(-GATE_LANE_DX if c.x == 20 else 0.0, PATH_FEET_DY))

## "A"/"B": caminhos laterais com voltas; "C": reto pelo meio do buraco da muralha
## (x = 640), do topo até a base — usado pelo Night King.
func get_full_path(spawn: String) -> Array:
	match spawn:
		"A": return path_a
		"B": return path_b
		_:
			var x := float((GATE_COL + GATE_WIDTH / 2) * TILE_SIZE)
			return [Vector2(x, 0.0), Vector2(x, float(ROWS * TILE_SIZE))]

# ---------------------------------------------------------------------------
# Estradas da floresta — ninguém anda entre as árvores. Formato de pente: uma estrada
# horizontal (linha 7) e três verticais (A, meio/portão e B) que descem do topo até ela;
# a do meio continua até o portão.

func _forest_road_y() -> float:
	return cell_to_world(_PATH_A_CELLS[1]).y

func _forest_road_xs() -> Array:
	return [cell_to_world(_PATH_A_CELLS[0]).x, float((GATE_COL + GATE_WIDTH / 2) * TILE_SIZE),
			cell_to_world(_PATH_B_CELLS[0]).x]

## Ponto mais próximo de `p` em alguma estrada da floresta.
func snap_to_forest_road(p: Vector2) -> Vector2:
	var road_y := _forest_road_y()
	var xs := _forest_road_xs()
	var best := Vector2(clampf(p.x, xs[0], xs[2]), road_y)
	for i in xs.size():
		var y_max := float(WALL_ROW_START * TILE_SIZE) if i == 1 else road_y
		var c := Vector2(xs[i], clampf(p.y, 0.0, y_max))
		if p.distance_to(c) < p.distance_to(best):
			best = c
	return best

## Waypoints de `from` até `to` só pelas estradas da floresta (os dois já na estrada).
func forest_route(from: Vector2, to: Vector2) -> Array:
	var road_y := _forest_road_y()
	var a := snap_to_forest_road(from)
	var b := snap_to_forest_road(to)
	var route: Array = []
	if a.distance_to(from) > 4.0:
		route.append(a)
	var same_vertical := is_equal_approx(a.x, b.x) and a.y != road_y and b.y != road_y
	var both_on_road := is_equal_approx(a.y, road_y) and is_equal_approx(b.y, road_y)
	if not same_vertical and not both_on_road:
		if not is_equal_approx(a.y, road_y): route.append(Vector2(a.x, road_y))
		if not is_equal_approx(b.y, road_y): route.append(Vector2(b.x, road_y))
	route.append(b)
	return route

# ---------------------------------------------------------------------------
# Slots de torre

func _create_pads() -> void:
	for cell in _PAD_CELLS:
		var pad := TowerSlot.new()
		pad.cell     = cell
		pad.position = cell_to_world(cell)
		add_child(pad)
		pad.pad_clicked.connect(func(p): pad_clicked.emit(p))
		_pads.append(pad)
	for pos in _PAD_POS:
		var pad := TowerSlot.new()
		pad.cell     = world_to_cell(pos)
		pad.position = pos
		add_child(pad)
		pad.pad_clicked.connect(func(p): pad_clicked.emit(p))
		_pads.append(pad)

## Barricada na estrada do meio do pátio (caminho C do Night King, x = 800), na altura da
## fileira de baixo de slots — as torres do meio atiram nele enquanto ele quebra.
const BARRICADE_POS := Vector2(800.0, 770.0)

func _create_barricade() -> void:
	var b := preload("res://barricade.gd").new()
	b.position = BARRICADE_POS
	add_child(b)

func get_pads() -> Array:
	return _pads


# ---------------------------------------------------------------------------
# Coordenadas

func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * TILE_SIZE, (cell.y + 0.5) * TILE_SIZE)

func world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(
		clamp(int(pos.x / TILE_SIZE), 0, COLS - 1),
		clamp(int(pos.y / TILE_SIZE), 0, ROWS - 1)
	)

# ---------------------------------------------------------------------------
# Background

func _load_background() -> void:
	var tex: Texture2D = load(BG_PATH)
	var bg  := Sprite2D.new()
	bg.texture        = tex
	bg.centered       = false
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.scale = Vector2.ONE * float(COLS * TILE_SIZE) / tex.get_width()   # escala inteira (×4), sem distorcer
	bg.z_index = -2   ## chão: sempre embaixo dos círculos de torre (z -1) e dos bonecos (z 0)
	add_child(bg)
	move_child(bg, 0)
	_build_outside(tex, bg.scale.x)

## Tela mais larga (celular) ou mais alta (tablet) que 16:9: o cenário continua em volta do mapa,
## escurecido para mostrar que ali não se joga. Em 16:9 fica tudo fora da tela.
const OUTSIDE_SHADE := Color(0.02, 0.04, 0.09, 0.62)
const TOP_ROWS    := 64.0    ## linhas do fundo (px da arte) só com árvores e estradas verticais
const BOTTOM_ROWS := 40.0    ## idem no pátio

func _build_outside(tex: Texture2D, k: float) -> void:
	var map_size := tex.get_size() * k
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	for gx in [-1, 1]:   ## lados: espelhado, emenda certinho na muralha e nas estradas
		_outside_piece(tex, k, Rect2(0, 0, tw, th), Vector2(gx * map_size.x, 0)).flip_h = true
	for i in [1, 2, 3]:  ## em cima e embaixo: repete a faixa da borda (espelhado deixaria as árvores de ponta-cabeça)
		_outside_piece(tex, k, Rect2(0, 0, tw, TOP_ROWS), Vector2(0, -i * TOP_ROWS * k))
		_outside_piece(tex, k, Rect2(0, th - BOTTOM_ROWS, tw, BOTTOM_ROWS), Vector2(0, map_size.y + (i - 1) * BOTTOM_ROWS * k))
	## por cima dos bonecos (que entram e saem pela borda), abaixo do dragão e do menu de torre
	var w := map_size.x
	var h := map_size.y
	for r in [Rect2(-w, -h, w, h * 3.0), Rect2(w, -h, w, h * 3.0), Rect2(0, -h, w, h), Rect2(0, h, w, h)]:
		var shade := Polygon2D.new()
		shade.color   = OUTSIDE_SHADE
		shade.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		shade.z_index = 100
		add_child(shade)

func _outside_piece(tex: Texture2D, k: float, region: Rect2, pos: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture        = tex
	s.centered       = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.region_enabled = true
	s.region_rect    = region
	s.scale          = Vector2.ONE * k
	s.position       = pos
	s.z_index        = -3
	add_child(s)
	return s

func _build_foreground() -> void:
	var atlas: Texture2D = load(FG_PATH)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FG_JSON_PATH))
	var k := float(COLS * TILE_SIZE) / float(data["source_size"][0])   # mesma escala do fundo (×4)
	for piece in data["pieces"]:
		var a: Array = piece["atlas"]
		var base_y := float(piece["base"]) * k
		var holder := Node2D.new()
		holder.position = Vector2(0.0, base_y - FG_SORT_OFFSET)
		var spr := Sprite2D.new()
		spr.texture        = atlas
		spr.region_enabled = true
		spr.region_rect    = Rect2(a[0], a[1], a[2], a[3])
		spr.centered       = false
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.scale          = Vector2.ONE * k
		spr.position       = Vector2(float(piece["pos"][0]) * k, float(piece["pos"][1]) * k - holder.position.y)
		holder.add_child(spr)
		add_child(holder)

# ---------------------------------------------------------------------------
# Colisão da muralha

func _build_wall_collision() -> void:
	var right_col := GATE_COL + GATE_WIDTH
	_add_static_block(0,         WALL_ROW_START, GATE_COL,           WALL_ROW_END - WALL_ROW_START)
	_add_static_block(right_col, WALL_ROW_START, COLS - right_col,   WALL_ROW_END - WALL_ROW_START)
	## laterais da guarita (pedra dos dois lados do arco): o Jon só passa pelo vão escuro
	var y0 := float(WALL_ROW_START * TILE_SIZE)
	var hh := WALL_SOLID_BOTTOM - y0
	## a guarita (peça da frente do mapa) desce até y 576 e fica por cima de quem está acima
	## dessa linha: as laterais dela bloqueiam até lá, senão o Jon "entra" na pedra
	var gh := GATEHOUSE_BOTTOM - y0
	## +16 px para fora: o desenho do Jon é mais largo que o círculo de colisão
	_add_static_rect(Rect2(GATE_COL * TILE_SIZE - 16.0, y0, GATE_OPEN_X0 - GATE_COL * TILE_SIZE + 16.0, gh))
	_add_static_rect(Rect2(GATE_OPEN_X1, y0, right_col * TILE_SIZE - GATE_OPEN_X1 + 16.0, gh))

func _add_static_rect(r: Rect2) -> void:
	var body  := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask  = 0
	var shape := CollisionShape2D.new()
	var rect  := RectangleShape2D.new()
	rect.size      = r.size
	shape.position = r.size / 2.0
	shape.shape    = rect
	body.position  = r.position
	body.add_child(shape)
	add_child(body)

func _add_static_block(col: int, row: int, w: int, h: int) -> void:
	var body  := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask  = 0
	var shape := CollisionShape2D.new()
	var rect  := RectangleShape2D.new()
	rect.size      = Vector2(w * TILE_SIZE, WALL_SOLID_BOTTOM - row * TILE_SIZE if row == WALL_ROW_START else h * TILE_SIZE)
	shape.position = rect.size / 2.0
	shape.shape    = rect
	body.position  = Vector2(col * TILE_SIZE, row * TILE_SIZE)
	body.add_child(shape)
	add_child(body)
