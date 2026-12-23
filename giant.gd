class_name Giant
extends "res://enemy_base.gd"

## Gigante de gelo (onda 3; substituiu o caveirão): osso gigante na mão. Lento, muita vida.

func _setup() -> void:
	bone_death = true   ## desmonta em ossos ao morrer (usuário 14/12)
	max_hp       = 720.0   ## 420 → 720 (usuário: "aumente bastante a vida… que dê trabalho"); espada de fogo: 12 golpes
	hp           = 720.0
	melee_damage = 18.0    ## 30 → 18 para o Jon aguentar a luta longa (~12 s)
	move_speed   = 20.0    ## "bem lentão" (esqueleto 49, lobo 90)
	lives_damage = 2
	gold_reward  = 50     ## 2 × 50 = 100 → com os 200 dos lobos, 300 antes do Night King
	char_folder  = "giant"
	sprite_px    = 140.0   ## PNG de 112 px a 1,25× (≈ 126 px de altura, a do antigo caveirão)
	walk_frame_time   = 0.24   ## passos pesados e pausados (padrão 0,12)
	attack_frame_time = 0.17   ## 8 quadros: mesmo ritmo de antes (4 × 0,34)
	attack_hit_frame  = 4
	crystal_resist    = 0.6    ## o raio do vidro de dragão fere razoavelmente (5,4/s) — pedido do usuário
	tower_resist      = 0.12   ## torres dão só 12% (usuário: "recebe muito pouco dano de todas as torres")
