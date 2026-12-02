extends Node2D

## Status de choque (torre de vidro de dragão): raiozinhos roxos percorrendo o corpo do inimigo.
## Desenhado à mão em _draw: 3 faíscas em zigue-zague entre pontos sorteados dentro do corpo,
## pulando de lugar. `radius`/`height` vêm do tamanho do inimigo.

var radius := 18.0
var height := 40.0   ## altura do corpo (a elipse fica no meio dele)
var _t := 0.0
var _seed := 0

func _ready() -> void:
	z_index = 2
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m

func _process(delta: float) -> void:
	_t += delta
	if int(_t * 24.0) != _seed:
		_seed = int(_t * 24.0)   ## redesenha o zigue-zague 24× por segundo
		queue_redraw()

func _draw() -> void:
	## raiozinhos curtos correndo PELO corpo (não em volta): cada um liga dois pontos
	## sorteados dentro do corpo, em zigue-zague, e muda de lugar a cada redesenho
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var w := radius * 0.9
	for k in 3:
		var a := Vector2(rng.randf_range(-w, w), -rng.randf_range(height * 0.15, height * 0.85))
		var b := a + Vector2(rng.randf_range(-w, w), rng.randf_range(-height * 0.35, height * 0.35))
		b.x = clampf(b.x, -w, w)
		b.y = clampf(b.y, -height * 0.9, -height * 0.1)
		var pts := PackedVector2Array([a])
		var n := 4
		var nrm := (b - a).normalized().orthogonal()
		for i in range(1, n):
			pts.append(a.lerp(b, float(i) / n) + nrm * rng.randf_range(-4.0, 4.0))
		pts.append(b)
		draw_polyline(pts, Color(0.65, 0.3, 1.0, 0.5), 4.0)
		draw_polyline(pts, Color(0.95, 0.85, 1.0, 0.95), 1.5)
