class_name Skeleton
extends "res://enemy_base.gd"

## Vagante (esqueleto/wight): inimigo comum. O Night King é o chefe (o dobro do Jon Snow).

func _setup() -> void:
	bone_death = true   ## desmonta em ossos ao morrer (usuário 14/12)
	max_hp       = 40.0   ## 25 → 20 → 30 → 24 → 28 → 40 (pedido do usuário: mais vida)
	hp           = 40.0
	melee_damage = 12.5
	move_speed   = 49.0   ## 55 → 45 → 50 → 47 → 49
	lives_damage = 1
	gold_reward  = 10     ## 10 → 8 → 10 → 9 → 10 (pedido do usuário)
	char_folder  = "skeleton"
	sprite_px    = 67.0   ## esqueleto magro (01/12/2026): PNG de 40 px a ~1,67× (boneco de 36 px → ≈ 60 px = altura do Jon e do Night King)
