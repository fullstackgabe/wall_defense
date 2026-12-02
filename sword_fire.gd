extends Node2D

## Espada de fogo do Jon: a cada quadro acha os pixels da lâmina no sprite atual (aço azulado,
## inclusive o rastro do golpe), pinta a lâmina em brasa laranja por cima e solta chamas
## exatamente desses pontos — o fogo acompanha a arte da espada em todas as animações.

var sprite: Sprite2D
var _cache: Dictionary = {}      ## Texture2D → PackedVector2Array (pixels da lâmina, coords da textura)
var _cur: PackedVector2Array
var _tex: Texture2D
var _fire: CPUParticles2D
var _glow: CPUParticles2D
var _t := 0.0

const _SoftFire = preload("res://soft_fire.gd")

func _ready() -> void:
	z_index = 1
	_fire = _particles(46, 0.45, 0.22, 0.4,
		[Color(1.0, 0.85, 0.35, 0.95), Color(1.0, 0.45, 0.08, 0.75), Color(0.35, 0.06, 0.0, 0.0)], true)
	_glow = _particles(16, 0.3, 0.5, 0.8,
		[Color(1.0, 0.6, 0.15, 0.35), Color(1.0, 0.4, 0.05, 0.15), Color(1.0, 0.3, 0.0, 0.0)], true)

func _particles(n: int, life: float, a: float, b: float, cols: Array, add: bool) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.texture = _SoftFire.soft_tex()
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINTS
	p.direction = Vector2(0, -1)
	p.spread = 25.0
	p.initial_velocity_min = 15.0
	p.initial_velocity_max = 45.0
	p.gravity = Vector2(0, -60)
	p.scale_amount_min = a
	p.scale_amount_max = b
	var c := Curve.new()
	c.add_point(Vector2(0, 1.0))
	c.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray(cols)
	p.color_ramp = g
	if add:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = m
	add_child(p)
	return p

static func _blade_pixels(tex: Texture2D) -> PackedVector2Array:
	var out := PackedVector2Array()
	var img := tex.get_image()
	if img == null:
		return out
	if img.is_compressed():
		img.decompress()
	var w := img.get_width()
	var h := img.get_height()
	## 1) aço da lâmina: azulado-claro ou cinza/branco (a pele é quente, a roupa é escura)
	var blade := {}
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			var l := (c.r + c.g + c.b) / 3.0
			if c.a > 0.5 and ((c.b - c.r > 0.15 and l > 0.38) or (c.b >= c.r - 0.05 and l > 0.45)):
				blade[Vector2i(x, y)] = true
	## 2) cresce 2 px para pegar a sombra/fio mais escuro da lâmina
	var cur: Array = blade.keys()
	for _i in 2:
		var nxt: Array = []
		for p in cur:
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = p + d
				if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or blade.has(q):
					continue
				var c := img.get_pixel(q.x, q.y)
				if c.a > 0.5 and c.b - c.r > 0.05 and (c.r + c.g + c.b) / 3.0 > 0.2:
					blade[q] = true
					nxt.append(q)
		cur = nxt
	## 3) só pedaços com 6+ pixels (tira fivela e brilhos soltos)
	var seen := {}
	for p in blade.keys():
		if seen.has(p):
			continue
		var comp: Array = [p]
		seen[p] = true
		var k := 0
		while k < comp.size():
			var a: Vector2i = comp[k]
			k += 1
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					var q := a + Vector2i(dx, dy)
					if blade.has(q) and not seen.has(q):
						seen[q] = true
						comp.append(q)
		if comp.size() >= 6:
			for q in comp:
				out.append(Vector2(q.x, q.y))
	return out

## pixel da textura → coordenadas locais do Jon (pai deste nó)
func _to_local_pts(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var size := sprite.texture.get_size()
	var base := sprite.offset - (size / 2.0 if sprite.centered else Vector2.ZERO)
	var xf := sprite.get_transform()
	for p in pts:
		var q := p + Vector2(0.5, 0.5)
		if sprite.flip_h:
			q.x = size.x - q.x
		out.append(xf * (base + q))
	return out

func _process(delta: float) -> void:
	_t += delta
	if sprite == null or sprite.texture == null:
		return
	if sprite.texture != _tex:
		_tex = sprite.texture
		if not _cache.has(_tex):
			_cache[_tex] = _blade_pixels(_tex)
		_cur = _to_local_pts(_cache[_tex])
		var on := _cur.size() > 0
		_fire.emitting = on
		_glow.emitting = on
		if on:
			_fire.emission_points = _cur
			_glow.emission_points = _cur
	queue_redraw()

func _draw() -> void:
	if _cur.is_empty():
		return
	## lâmina em brasa: cada pixel do aço vira laranja/amarelo tremulando
	var s := sprite.scale.x
	for i in _cur.size():
		var k := 0.5 + 0.5 * sin(_t * 18.0 + i * 0.7)
		var col := Color(1.0, 0.55 + 0.35 * k, 0.12 + 0.25 * k, 0.85)
		draw_rect(Rect2(_cur[i] - Vector2(s, s) * 0.5, Vector2(s, s)), col)
