class_name NightKing
extends "res://enemy_base.gd"

func _setup() -> void:
	## Dobro do Jon Snow (MAX_HP 200, ATTACK_DAMAGE 11) — pedido do usuário, 26/10/2026.
	max_hp       = 450.0   ## 400 → 600 → 500 → 560 → 450 (só o raio do vidro de dragão o fere: 18/s)
	hp           = 450.0
	move_speed   = 45.0
	lives_damage = 3      ## passou = perde 3 vidas (todas, no começo)
	gold_reward  = 50
	barricade_mult = 1.7  ## quebra a barricada mais rápido (300 ÷ 37 ≈ 8 golpes; antes 14)
	hero_resist  = 0.15   ## o Jon fere pouco o Night King (~2 por golpe); quem mata são as torres de vidro de dragão
	melee_damage = 22.0
	char_folder  = "night_king"
	sprite_px    = 78.4    ## 70% do PNG (usuário 23/12: personagens menores)
	attack_frame_time = 0.14   ## 8 quadros: mesmo ritmo de antes (4 × 0,28)
	attack_hit_frame  = 4
