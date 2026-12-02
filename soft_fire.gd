extends Node2D

## Fogo verde de partículas suaves (bolinhas redondas com borda esfumada), em duas camadas:
## corpo verde que sobe e encolhe (forma de labareda) + miolo claro com brilho aditivo.
## Usado no topo da torre de fogovivo, na bola de chama (rastro, local = false) e no fogo do chão.

@export var width := 10.0      ## meia-largura da base
@export var height := 30.0     ## altura aproximada das labaredas
@export var size := 1.0        ## escala das partículas
@export var amount := 36
@export var local := true      ## false: as partículas ficam para trás quando o nó anda (rastro)
@export var orange := false    ## true: fogo comum laranja (espada de fogo do Jon)

static var _tex: Texture2D
var _parts: Array = []

static func soft_tex() -> Texture2D:
	if _tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 32
		t.height = 32
		_tex = t
	return _tex

func set_emitting(on: bool) -> void:
	for p in _parts:
		p.emitting = on

func _ready() -> void:
	var life := 0.6
	## corpo da chama
	var body := [Color(0.55, 1.0, 0.35, 0.85), Color(0.3, 0.85, 0.18, 0.6), Color(0.35, 0.9, 0.2, 0.0)]   ## some no verde, sem rabo escuro
	var core := [Color(0.95, 1.0, 0.8, 0.9), Color(0.55, 1.0, 0.35, 0.5), Color(0.3, 0.9, 0.2, 0.0)]
	if orange:
		body = [Color(1.0, 0.75, 0.25, 0.9), Color(0.95, 0.35, 0.05, 0.7), Color(0.3, 0.05, 0.0, 0.0)]
		core = [Color(1.0, 1.0, 0.8, 0.95), Color(1.0, 0.7, 0.2, 0.5), Color(0.9, 0.3, 0.0, 0.0)]
	_parts.append(_layer(amount, life, 0.55, 0.85, body, false))
	## miolo claro (soma luz)
	_parts.append(_layer(int(amount * 0.7), life * 0.6, 0.35, 0.55, core, true))

func _layer(n: int, life: float, smin: float, smax: float, cols: Array, add: bool) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = maxi(n, 4)
	p.lifetime = life
	p.local_coords = local
	p.texture = soft_tex()
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(width * (0.6 if add else 1.0), 2.0)
	p.direction = Vector2(0, -1)
	p.spread = 12.0
	p.initial_velocity_min = height / life * 0.5
	p.initial_velocity_max = height / life * 0.9
	p.gravity = Vector2(0, -height * 0.8)
	p.scale_amount_min = smin * size
	p.scale_amount_max = smax * size
	var c := Curve.new()
	c.add_point(Vector2(0, 1.0))
	c.add_point(Vector2(1, 0.25))   ## encolhe subindo → ponta de labareda
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray(cols)
	p.color_ramp = g
	if add:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = m
	p.emitting = true
	add_child(p)
	return p
