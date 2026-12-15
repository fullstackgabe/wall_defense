class_name Wolf
extends "res://enemy_base.gd"

## Lobo-gigante zumbi: inimigo da onda 2. Mais rápido e mais forte que o esqueleto.

func _setup() -> void:
	die_sound = "wolf_die"   ## "Dog death cry" (Freesound 724927, CC0), escolha do usuário 14/12
	max_hp       = 80.0   ## 44 → 65 → 80 (uma torre de fogovivo sozinha segurava a onda)
	hp           = 80.0
	melee_damage = 7.0
	attack_frame_time = 0.08   ## 8 quadros → mordida em ~0,65 s (antes 2,2 s: "mordida muito lenta")
	attack_hit_frame  = 3
	move_speed   = 90.0   ## 72 → 90 (pedido do usuário: mais rápido)
	lives_damage = 1
	gold_reward  = 4      ## 50 lobos × 4 = 200
	char_folder  = "wolf"
	fire_weakness = 2.4   ## acerto direto da bola mata: (12 explosão + 6/s × 4 s queimadura) × 2,4 ≈ 86 ≥ 80 de vida; só pisar no fogo depois (≈ 58) não mata
	sprite_px    = 84.0   ## PNG de 84 px a 1,0× (o lobo tem ≈ 47 px de altura; personagens ≈ 60)
