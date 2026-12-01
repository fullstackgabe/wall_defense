class_name Skeleton
extends "res://enemy_base.gd"

## Vagante (esqueleto/wight): inimigo comum. O Night King é o chefe (o dobro do Jon Snow).

func _setup() -> void:
	max_hp       = 24.0   ## 25 → 20 → 30 → 24 (meio-termo entre “fácil demais” e “roubado”)
	hp           = 24.0
	melee_damage = 12.5
	move_speed   = 47.0   ## 55 → 45 → 50 → 47
	lives_damage = 1
	gold_reward  = 10     ## 10 → 8 → 10
	char_folder  = "skeleton"
	sprite_px    = 71.0   ## PNG de 40 px a ~1,78× (boneco de 34 px → ≈ 60 px = mesma altura do Jon e do Night King)
