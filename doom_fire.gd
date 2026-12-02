class_name DoomFire
extends Sprite2D

## Fogo procedural no estilo do fogo do Doom (propagação de calor de baixo para cima, com
## desvio aleatório), em VERDE (fogovivo). Cada pixel do Image = 1 pixel de arte; a escala
## vem de fora (igual à escala da torre). A base (linha de baixo) fica no ponto do nó.

@export var fire_w := 26          ## largura em pixels de arte
@export var fire_h := 26          ## altura máxima
@export var hot_from := 3         ## colunas da base que queimam (de hot_from a fire_w - hot_from)
@export var updates_per_sec := 24.0
@export var decay_extra := 0.8    ## quanto mais alto, mais baixa a chama
var lit := true                    ## false: a base esfria e o fogo vai morrendo
var base_oval := 0                 ## > 0: as últimas N linhas seguem uma curva oval (sem borda reta)

## paleta: 0 = transparente; sobe de verde-escuro para verde vivo e quase branco
const PALETTE := [
	Color(0, 0, 0, 0),
	Color8(8, 24, 8, 140), Color8(12, 36, 10, 170), Color8(16, 52, 14, 200), Color8(20, 70, 20, 230),
	Color8(24, 88, 22), Color8(30, 108, 26), Color8(36, 128, 30), Color8(42, 148, 34),
	Color8(50, 166, 38), Color8(58, 184, 42), Color8(68, 200, 46), Color8(80, 214, 52),
	Color8(96, 226, 60), Color8(112, 236, 70), Color8(130, 242, 82), Color8(150, 246, 96),
	Color8(170, 250, 112), Color8(190, 252, 132), Color8(210, 254, 156), Color8(228, 255, 182),
	Color8(242, 255, 210),
]

var _fire: PackedInt32Array
var _img: Image
var _tex: ImageTexture
var _acc := 0.0
var _max := PALETTE.size() - 1

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = false
	_fire = PackedInt32Array()
	_fire.resize(fire_w * fire_h)
	for x in range(hot_from, fire_w - hot_from):
		_fire[(fire_h - 1) * fire_w + x] = _max
	_img = Image.create(fire_w, fire_h, false, Image.FORMAT_RGBA8)
	_tex = ImageTexture.create_from_image(_img)
	texture = _tex
	offset = Vector2(-fire_w / 2.0, -fire_h)   ## base no ponto do nó
	for i in 30:   ## já começa acesa
		_step()
	_paint()

func _process(delta: float) -> void:
	_acc += delta
	var dt := 1.0 / updates_per_sec
	if _acc < dt:
		return
	while _acc >= dt:
		_acc -= dt
		_step()
	_paint()

func _step() -> void:
	## base tremula um pouco (algumas colunas esfriam de vez em quando)
	## base: mais quente no meio, mais fria nas bordas (a chama afina dos lados)
	var mid := fire_w / 2.0
	var half := mid - hot_from
	for x in fire_w:
		var d := absf(x + 0.5 - mid) / maxf(half, 1.0)
		var heat := 0 if (d > 1.0 or not lit) else int(round(_max * (1.0 - 0.45 * d * d)))
		if heat > 0 and randf() < 0.15:
			heat -= 4
		_fire[(fire_h - 1) * fire_w + x] = maxi(0, heat)
	for x in fire_w:
		for y in range(1, fire_h):
			var src := y * fire_w + x
			var p := _fire[src]
			if p == 0:
				_fire[src - fire_w] = 0
			else:
				var r := randi() & 3
				var dst := clampi(src - r + 1, 0, _fire.size() - 1) - fire_w
				if dst >= 0:
					_fire[dst] = maxi(0, p - (r & 1) - (1 if randf() < decay_extra else 0))   ## esfria subindo: línguas irregulares

func _paint() -> void:
	var cx := fire_w / 2.0
	for y in fire_h:
		for x in fire_w:
			var c: Color = PALETTE[_fire[y * fire_w + x]]
			if base_oval > 0 and y >= fire_h - base_oval:
				## dentro da metade de baixo de uma elipse (largura toda, altura base_oval)
				var dy := float(y - (fire_h - base_oval)) / base_oval
				var dx := (x + 0.5 - cx) / cx
				if dx * dx + dy * dy > 1.0:
					c = Color(0, 0, 0, 0)
			_img.set_pixel(x, y, c)
	_tex.update(_img)
