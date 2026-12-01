class_name Skeleton
extends "res://enemy_base.gd"

## Vagante (esqueleto/wight): inimigo comum. O Night King é o chefe (o dobro do Jon Snow).

func _setup() -> void:
	max_hp       = 30.0   ## 25 → 20 → 30 (equilíbrio 01/12/2026: ficou fácil demais)
	hp           = 30.0
	melee_damage = 12.5
	move_speed   = 50.0   ## 55 → 45 → 50
	lives_damage = 1
	gold_reward  = 8      ## era 10
	char_folder  = "skeleton"
	sprite_px    = 46.0   ## PNG de 40 px a 1,15× (boneco de 34 px → ≈ 39 px no mundo; Jon ≈ 43, Night King ≈ 49)
