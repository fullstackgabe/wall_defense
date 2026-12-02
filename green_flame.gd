extends Sprite2D

## Chama verde de fogovivo animada (8 quadros desenhados pela IA em fx/green_flame/).
## Usada no fogo do chão da explosão e em cima dos inimigos queimando.
## `put_out()` faz a chama encolher e sumir.

static var _frames: Array = []
const FRAME_TIME := 0.08

var _t := 0.0
var _dying := false
var _base_scale := Vector2.ONE

static func frames() -> Array:
	if _frames.is_empty():
		for i in 8:
			var p := "res://fx/green_flame/frame_%03d.png" % i
			if ResourceLoader.exists(p):
				_frames.append(load(p))
	return _frames

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = true
	offset = Vector2(0, -16)   ## a base da chama fica no nó
	var f := frames()
	_t = randf() * FRAME_TIME * f.size()   ## cada chama começa num quadro diferente
	if not f.is_empty():
		texture = f[0]
	_base_scale = scale
	scale = _base_scale * 0.2
	var tw := create_tween()
	tw.tween_property(self, "scale", _base_scale, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func put_out() -> void:
	if _dying:
		return
	_dying = true
	var tw := create_tween()
	tw.tween_property(self, "scale", _base_scale * Vector2(0.6, 0.15), 0.45)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.45)
	tw.tween_callback(queue_free)

func _process(delta: float) -> void:
	var f := frames()
	if f.is_empty():
		return
	_t += delta
	texture = f[int(_t / FRAME_TIME) % f.size()]
