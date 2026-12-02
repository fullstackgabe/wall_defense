extends Node2D

## Gelo do sopro do dragão na torre (arte da IA):
##  - cristais de gelo crescendo em volta da torre (fx/ice_shatter/frame_000) + nuvem de
##    gelo rodopiando por cima (fx/frost_cloud, 8 quadros em loop);
##  - shatter(): os cristais trincam e estouram em estilhaços (fx/ice_shatter 3–8) e somem.
## Fica no mapa (não anda com o dragão). A base fica no nó (pé da torre).

const SHATTER_TIME := 0.07
const CLOUD_TIME := 0.09

static var _ice: Array = []
static var _cloud: Array = []

var grow := 0.0           ## 0–1: quanto os cristais já cresceram
var _crystal: Sprite2D
var _fog: Sprite2D
var _t := 0.0
var _shattering := false
var _st := 0.0
var size_k := 3.5       ## cristais maiores, cobrindo mais a torre (usuário: "aumentar um pouco")

static func _load() -> void:
	if _ice.is_empty():
		for i in 9:
			_ice.append(load("res://fx/ice_shatter/frame_%03d.png" % i))
		for i in 8:
			_cloud.append(load("res://fx/frost_cloud/frame_%03d.png" % i))

func _ready() -> void:
	_load()
	z_as_relative = false
	z_index = 40   ## por cima da torre que está sendo congelada
	_crystal = Sprite2D.new()
	_crystal.texture = _ice[0]
	_crystal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_crystal.offset = Vector2(0, -26)        ## base dos cristais no pé
	_crystal.scale = Vector2.ZERO
	add_child(_crystal)
	_fog = Sprite2D.new()
	_fog.texture = _cloud[0]
	_fog.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fog.position = Vector2(0, -95)
	_fog.scale = Vector2.ONE * 2.0
	_fog.modulate.a = 0.0
	add_child(_fog)

func _process(delta: float) -> void:
	_t += delta
	if _shattering:
		_st += delta
		var i := 3 + int(_st / SHATTER_TIME)
		if i >= _ice.size():
			queue_free()
			return
		_crystal.texture = _ice[i]
		_fog.modulate.a = maxf(0.0, _fog.modulate.a - delta * 3.0)
	else:
		var k := size_k * clampf(grow, 0.0, 1.0)
		_crystal.scale = Vector2(k, k)
		_fog.modulate.a = minf(0.85, grow * 1.5)
	_fog.texture = _cloud[int(_t / CLOUD_TIME) % _cloud.size()]

func shatter() -> void:
	_shattering = true
	_st = 0.0
	_crystal.scale = Vector2.ONE * size_k
