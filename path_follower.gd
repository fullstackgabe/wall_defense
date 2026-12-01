class_name PathFollower
extends Node

var _path: Array         ## Array[Vector2]
var _speed: float = 55.0
var _idx: int = 1        ## next waypoint index
var _finished: bool = false
var _node: Node2D            ## quem anda (guardado no advance) — para medir a distância restante
var _total: float = 0.0      ## comprimento total do caminho

signal reached_end

func setup(path: Array, spd: float) -> void:
	_path = path
	_speed = spd
	_idx = 1
	_finished = false
	_total = 0.0
	for i in range(1, _path.size()):
		_total += (_path[i] - _path[i - 1]).length()

## Advances node along path. Returns movement vector this frame.
func advance(delta: float, node: Node2D) -> Vector2:
	_node = node
	if _finished or _path.size() < 2:
		return Vector2.ZERO

	var target: Vector2 = _path[_idx]
	var to_target: Vector2 = target - node.global_position
	var dist: float = to_target.length()
	var step: float = _speed * delta

	if step >= dist:
		node.global_position = target
		_idx += 1
		if _idx >= _path.size():
			_finished = true
			reached_end.emit()
		return to_target.normalized() * dist

	node.global_position += to_target.normalized() * step
	return to_target.normalized() * step

## Distância (px) que falta até o fim do caminho. As torres miram em quem tem MENOS:
## é o inimigo mais à frente, e vale para comparar caminhos diferentes (A, B, C).
func get_remaining() -> float:
	if _finished or _path.size() < 2:
		return 0.0
	var pos: Vector2 = _node.global_position if is_instance_valid(_node) else _path[0]
	var rest: float = pos.distance_to(_path[_idx])
	for i in range(_idx + 1, _path.size()):
		rest += (_path[i] - _path[i - 1]).length()
	return rest

## 0.0 = acabou de nascer, 1.0 = chegou ao fim (contínuo, pela distância percorrida).
func get_progress() -> float:
	if _total <= 0.0:
		return 1.0
	return clampf(1.0 - get_remaining() / _total, 0.0, 1.0)

func is_finished() -> bool:
	return _finished
