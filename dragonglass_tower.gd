class_name DragonglassTower
extends "res://archer_tower.gd"

## Torre de Vidro de Dragão: mais cara e lenta que a de flecha, dano alto e o dobro
## no Night King (vidro de dragão mata White Walkers). Atira o estilhaço de obsidiana.

func _init() -> void:
	tower_type   = "dragonglass"
	DAMAGE       = 18.0      ## o dobro da de flecha (9), pedido do usuário
	RANGE_PX     = 260.0
	FIRE_RATE    = 2.2       ## demora o dobro da de flecha (1,1 s) para atirar
	TOWER_HEIGHT_PX = 148.0   ## mesmo corpo da torre de flecha (arte de 57 px a 2,6×)
	ARROW_TOP_DY = 24.0
	sprite_path  = "res://characters/archer_tower/stopped.png"   ## mesmo corpo da de flecha
	top_sprite_path = "res://characters/dragonglass_tower/crystal.png"   ## cristal pequeno no suporte
	icon_path    = "res://characters/dragonglass_tower/icon.png"
	top_sprite_drop = 4.0   ## cristais pequenos na frente das ameias
	turret_scale = 1.0      ## aglomerado de cristais já desenhado no tamanho certo (1 px de arte = 1 px da torre)
	proj_texture = "res://projectiles/dragonglass_shard.png"
	proj_angle   = -0.25 * PI   ## o estilhaço aponta para cima-direita no PNG
	proj_speed   = 300.0     ## estilhaço mais lento que a flecha (480)
	proj_px      = 30.0
	boss_mult    = 2.0
	turret_folder = ""        ## sem balista; o estilhaço sai do cristal
