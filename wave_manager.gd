class_name WaveManager
extends Node

## Ondas fechadas (01/12/2026, pedido do usuário):
##   1 — só esqueletos;
##   2 — lobos-gigantes zumbis;
##   3 — gigantes zumbis, cada um com 2 esqueletos de escolta;
##   4 — final: o dragão de gelo cruza o mapa e destrói 2 torres; quando ele sai,
##       entra o Night King sozinho. Matar o Night King = vitória.
## Entre as ondas há uma pausa (BREAK_TIME) para construir.

const _Skeleton  = preload("res://skeleton.gd")
const _Wolf      = preload("res://wolf.gd")
const _Giant     = preload("res://giant.gd")
const _NightKing = preload("res://night_king.gd")
const _Dragon    = preload("res://dragon.gd")

const WAVES := [
	{"kind": "skeleton", "sends": 15, "interval": 3.3},   ## 30 esqueletos = 300 de ouro: 100 + 300 − 2 torres de flecha = 200 exatos para o fogovivo
	{"kind": "wolf",     "sends": 14, "interval": 2.4},   ## 14 levas × 3 + 8 extras = 50 lobos
	{"kind": "giant",    "sends": 2,  "interval": 9.0},   ## 2 caveirões (usuário: "só 2 já está bom")
	{"kind": "boss"},
]
const BREAK_TIME := 8.0
const FIRST_DELAY := 3.6   ## antes da 1ª horda, para construir

signal wave_changed(wave: int)        ## 1, 2, 3
signal wave_break(next_wave: int, seconds: float)
signal victory
signal enemy_killed(enemy)     ## carrega o poder da espada de fogo

var wave: int = 0                     ## 0 = antes da onda 1
var _map: Node2D
var _spawn_parent: Node2D
var _sends_left := 0
var _cooldown := 0.0
var _break := 0.0
var _boss = null
var _boss_spawned := false
var _finished := false
var _giant = null               ## caveirão vivo (onda 3: um de cada vez)
const GIANT_GAP := 4.0          ## s entre a morte de um caveirão e o próximo

func setup(map: Node2D, spawn_parent: Node2D) -> void:
	_map          = map
	_spawn_parent = spawn_parent
	_break = FIRST_DELAY

func total_waves() -> int:
	return WAVES.size()

func _process(delta: float) -> void:
	if _finished or GameState.state == GameState.State.GAME_OVER:
		return
	if _break > 0.0:
		_break -= delta
		if _break <= 0.0:
			_start_wave(wave + 1)
		return
	var w: Dictionary = WAVES[wave - 1]
	if w.kind == "boss":
		return   ## o dragão e o Night King cuidam do resto
	if w.kind == "giant" and is_instance_valid(_giant):
		## um caveirão por vez: o próximo só vem GIANT_GAP s depois de este morrer (ou passar)
		_cooldown = GIANT_GAP
		return
	if _sends_left > 0:
		_cooldown -= delta
		if _cooldown <= 0.0:
			_cooldown += w.interval
			_sends_left -= 1
			if w.kind == "giant":
				## um gigante por vez, alternando os lados, com 2 esqueletos de escolta
				## só o caveirão (sem escolta), um por vez, pela estrada do MEIO
				## (usuário: "libera um esqueletão mesmo pelo meio, melhor")
				_giant = _spawn_one(_Giant, "C")
			elif w.kind == "wolf":
				## alcateia: 3 lobos por leva (1 por lado + 1 num lado sorteado) + 1 extra em levas alternadas
				## (usuário: "só uma torre de fogo já deu conta das hordas de lobo")
				_spawn_one(_Wolf, "A")
				_spawn_one(_Wolf, "B")
				_spawn_one(_Wolf, "A" if randi() % 2 == 0 else "B")
				if _sends_left % 2 == 0 or _sends_left == 1:   ## 8 extras → 50 lobos
					_spawn_one(_Wolf, "A" if randi() % 2 == 0 else "B")
			else:
				_spawn_one(_Skeleton, "A")
				_spawn_one(_Skeleton, "B")
	elif get_tree().get_nodes_in_group("enemies").is_empty():
		_break = BREAK_TIME
		wave_break.emit(wave + 1, BREAK_TIME)

func _start_wave(n: int) -> void:
	wave = n
	wave_changed.emit(wave)
	pass   ## sem trompa de onda (usuário 14/12)
	var w: Dictionary = WAVES[wave - 1]
	if w.kind == "boss":
		var d = _Dragon.new()
		_spawn_parent.get_parent().add_child(d)
		d.pick_targets(_map.get_pads())
		d.gone.connect(_spawn_boss)
	else:
		_sends_left = w.sends
		_cooldown = 0.0

func _spawn_boss() -> void:
	if _boss_spawned:
		return
	_boss_spawned = true
	_boss = _spawn_one(_NightKing, "C")
	pass  ## som removido (usuário 14/12): Sfx.play("boss_roar", 0.0, 0.0)
	_boss.died.connect(func(_e, _r):
		_finished = true
		victory.emit())

func _spawn_one(kind, lane: String):
	var enemy = kind.new()
	if kind == _Giant:
		pass  ## som removido (usuário 14/12): Sfx.play("giant_stomp", 0.0, 0.0)
	_spawn_parent.add_child(enemy)
	enemy.start_path(_map.get_full_path(lane))
	enemy.died.connect(_on_enemy_died)
	enemy.escaped.connect(_on_enemy_escaped)
	return enemy

func _on_enemy_died(_enemy, reward: int) -> void:
	GameState.add_gold(reward)
	enemy_killed.emit(_enemy)

func _on_enemy_escaped(_enemy, damage: int) -> void:
	GameState.lose_lives(damage)


## ATALHO DE TESTE: pula direto para a onda n (limpa os inimigos da onda atual).
func debug_jump(n: int) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.queue_free()
	_giant = null
	_boss = null
	_boss_spawned = false
	_finished = false
	_sends_left = 0
	_break = 0.0
	_start_wave(clampi(n, 1, WAVES.size()))
