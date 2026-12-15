extends Node

const STARTING_GOLD := 200   ## 2 torres de flecha logo de cara (usuário decidiu manter 200)
const STARTING_LIVES := 3

var gold:  int = STARTING_GOLD
var lives: int = STARTING_LIVES

enum State { PREP, GAME_OVER }
var state: State = State.PREP
var started := false   ## já passou pela tela de início (não volta ao recarregar a cena)

signal gold_changed(value: int)
signal lives_changed(value: int)
signal state_changed(new_state: State)

func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)

func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	gold_changed.emit(gold)
	return true

func lose_lives(amount: int) -> void:
	lives = maxi(0, lives - amount)
	lives_changed.emit(lives)
	if lives == 0:
		_set_state(State.GAME_OVER)

## Volta ao início da partida (o autoload sobrevive ao recarregar a cena).
func reset() -> void:
	gold  = STARTING_GOLD
	lives = STARTING_LIVES
	gold_changed.emit(gold)
	lives_changed.emit(lives)
	_set_state(State.PREP)

func _set_state(new_state: State) -> void:
	state = new_state
	state_changed.emit(state)
