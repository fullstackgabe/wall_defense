extends Node2D
## Esqueleto desmontando (usuário 14/12: "animação dos esqueletos morrendo, os ossos caindo").
## Pega o quadro atual do sprite, corta em pedacinhos (blocos de pixels opacos = "ossos") que
## despencam com gravidade até o chão, quicam, giram um pouco, ficam um instante e somem.

const PIECE := 8.0          ## lado do pedaço, em px do mundo
const GRAVITY := 900.0
const STAY := 1.1           ## tempo parado no chão antes de sumir
const FADE := 0.5

var _parts: Array = []      ## [Sprite2D, vel: Vector2, spin: float, ground: float, settled: bool]
var _t := 0.0

## sprite: o Sprite2D do animador (filho do inimigo). Chamar depois de add_child na posição do pé.
func setup(sprite: Sprite2D) -> void:
	var tex: Texture2D = sprite.texture
	if tex == null:
		return
	var img := tex.get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	var k := sprite.scale.x
	var block := maxi(4, roundi(PIECE / k))   ## em px da arte: mesmo tamanho na tela para qualquer sprite
	var w := img.get_width()
	var h := img.get_height()
	var used := img.get_used_rect()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var top := float(used.position.y)
	var bottom := float(used.end.y)
	for by in range(used.position.y, used.end.y, block):
		for bx in range(used.position.x, used.end.x, block):
			var n := 0
			for yy in range(by, mini(by + block, h)):
				for xx in range(bx, mini(bx + block, w)):
					if img.get_pixel(xx, yy).a > 0.5:
						n += 1
			if n < 5:
				continue
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(bx, by, mini(block, w - bx), mini(block, h - by))
			var s := Sprite2D.new()
			s.texture = at
			s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			s.scale = sprite.scale
			s.flip_h = sprite.flip_h
			var cx := bx + at.region.size.x / 2.0 - w / 2.0
			if sprite.flip_h:
				cx = -cx
			var cy := by + at.region.size.y / 2.0 - h / 2.0
			s.position = sprite.position + Vector2(cx, cy) * k
			add_child(s)
			## quanto mais alto o pedaço, mais ele se espalha ao cair
			var hgt := 1.0 - (by - top) / maxf(1.0, bottom - top)
			var vel := Vector2(rng.randf_range(-70.0, 70.0) * (0.4 + hgt), rng.randf_range(-90.0, 0.0) * hgt)
			var ground := rng.randf_range(-4.0, 6.0)   ## espalha um pouco em profundidade
			_parts.append([s, vel, rng.randf_range(-6.0, 6.0), ground, false])

func _process(delta: float) -> void:
	_t += delta
	for p in _parts:
		var s: Sprite2D = p[0]
		if p[4]:
			continue
		p[1].y += GRAVITY * delta
		s.position += p[1] * delta
		s.rotation += p[2] * delta
		if s.position.y >= p[3]:
			s.position.y = p[3]
			if absf(p[1].y) > 120.0:
				p[1] = Vector2(p[1].x * 0.5, -p[1].y * 0.28)   ## quica
				p[2] *= 0.5
			else:
				p[4] = true   ## parou no chão
	if _t > STAY + 0.4:
		modulate.a = clampf(1.0 - (_t - STAY - 0.4) / FADE, 0.0, 1.0)
		if modulate.a <= 0.0:
			queue_free()
