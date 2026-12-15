class_name DragonglassTower
extends "res://archer_tower.gd"

## Torre de Vidro de Dragão: um mago de capuz branco (da cintura para cima, saindo do topo
## da torre) com as mãos levantadas e um cristal de vidro de dragão girando acima delas.
## O cristal solta um RAIO ROXO CONSTANTE no alvo, tirando vida aos poucos (DPS); o dobro
## no Night King (vidro de dragão mata White Walkers). O caveirão quase não sente (tower_resist).

var mage_path := "res://characters/dragonglass_tower/mage.png"   ## mage_black.png = versão de capuz preto
const CRYSTAL_PATH := "res://characters/dragonglass_tower/crystal_float.png"
const RIM_Y0 := 30.0   ## faixa das ameias da frente no PNG do corpo (80×80)
const RIM_Y1 := 36.0
const SHOCK_DPS := 3.0     ## dano por segundo do choque
const SHOCK_TIME := 2.5    ## s de choque depois do último toque do raio
const DPS          := 9.0      ## dano por segundo do raio (antes: 18 a cada 2,2 s ≈ 8,2/s)

var _mage: Sprite2D
var _crystal: Sprite2D
var _crystal_base: Vector2
var _crystal_k := 1.0
var _glow: Sprite2D
var _crystal_frames: Array = []
var _hand_arcs: Array = []      ## raiozinhos das mãos do mago até o cristal
var _hands: Array = []
var _beam_glow: Line2D
var _beam: Line2D
var _beam_t := 0.0
var _zap_cd := 0.0   ## intervalo do som do raio (zap repete enquanto o raio está ligado)
var _t := 0.0

func _init() -> void:
	tower_type   = "dragonglass"
	DAMAGE       = DPS
	RANGE_PX     = 260.0
	FIRE_RATE    = 0.0
	TOWER_HEIGHT_PX = 148.0
	sprite_path  = "res://characters/dragonglass_tower/body.png"   ## corpo sem ameias nem neve, com um buraco escuro no topo
	icon_path    = "res://characters/dragonglass_tower/icon.png"
	boss_mult    = 2.0
	turret_folder = ""
	top_sprite_path = ""

func _build_turret(k: float, tex_size: Vector2) -> void:
	var mount := _sprite.position + (mount_px - tex_size / 2.0) * k
	## mago saindo do buraco escuro do topo
	_mage = Sprite2D.new()
	_mage.texture = load(mage_path)
	_mage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	## sai do buraco: recortado na cintura, com a base do recorte na borda da frente do buraco
	_mage.centered = false
	_mage.offset = Vector2(-20, -20)
	_mage.region_enabled = true
	_mage.region_rect = Rect2(0, 0, 40, 24)
	_crystal_k = k * 0.34   ## cristal mais baixo (usuário: "menor a altura")
	var mk := k * 0.9   ## bem maior (usuário: "esse personagem em cima tá muito pequeno")
	_mage.scale = Vector2.ONE * mk
	## cintura do mago (linha ~22 do PNG de 40) logo atrás das ameias da frente (linha 25 do corpo)
	var lip := _sprite.position + (Vector2(40, 32) - tex_size / 2.0) * k   ## borda da frente do buraco
	_mage.position = lip - Vector2(0, (24.0 - 20.0) * mk)
	add_child(_mage)
	## cristal girando acima das mãos
	for i in 8:
		var fp := "res://characters/dragonglass_tower/crystal_spin/frame_%03d.png" % i
		if ResourceLoader.exists(fp):
			_crystal_frames.append(load(fp))
	_crystal = Sprite2D.new()
	_crystal.texture = _crystal_frames[0] if _crystal_frames.size() > 0 else load(CRYSTAL_PATH)
	_crystal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_crystal.scale = Vector2.ONE * _crystal_k
	_crystal_base = _mage.position + Vector2(0, -18.0 * mk - 15.0 * _crystal_k - 8.0)   ## acima do capuz, sem encostar na cabeça
	_crystal.position = _crystal_base
	_crystal.z_index = 1
	add_child(_crystal)
	## brilho roxo em volta do cristal (soma luz, pulsando)
	_glow = Sprite2D.new()
	_glow.texture = preload("res://soft_fire.gd").soft_tex()
	_glow.modulate = Color(0.7, 0.3, 1.0, 0.55)
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = gm
	_glow.scale = Vector2.ONE * 2.4
	_glow.position = _crystal_base
	_glow.z_index = 1
	add_child(_glow)
	move_child(_glow, _crystal.get_index())
	_turret = _crystal      ## para o resto do código (origem do raio)
	## mãos do mago (no PNG de 40×40: ~(6,12) e (34,12)) → raiozinhos até o cristal
	for hx in [6.0, 34.0]:
		_hands.append(_mage.position + (Vector2(hx, 12.0) - Vector2(20, 20)) * mk)
		var g := _make_line(4.0, Color(0.7, 0.35, 1.0, 0.35))
		var c := _make_line(1.5, Color(0.95, 0.8, 1.0, 0.95))
		g.z_as_relative = true
		c.z_as_relative = true
		g.z_index = 2
		c.z_index = 2
		_hand_arcs.append([g, c])
	## raio: brilho largo + núcleo fino, por cima de tudo
	_beam_glow = _make_line(9.0, Color(0.65, 0.25, 1.0, 0.35))
	_beam = _make_line(3.0, Color(0.92, 0.75, 1.0, 1.0))

func _make_line(w: float, c: Color) -> Line2D:
	var l := Line2D.new()
	l.width = w
	l.default_color = c
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	l.material = m
	l.z_as_relative = false
	l.z_index = 30
	l.visible = false
	add_child(l)
	return l

func _process(delta: float) -> void:
	_t += delta
	_enemies_in_range = _enemies_in_range.filter(func(e): return is_instance_valid(e))
	## cristal girando (largura vai e volta) e flutuando
	if _crystal:
		if _crystal_frames.size() > 1:
			_crystal.texture = _crystal_frames[int(_t / 0.4) % _crystal_frames.size()]   ## giro desenhado pela IA (devagar, pedido do usuário)
		else:
			_crystal.scale.x = _crystal_k * maxf(0.15, absf(cos(_t * 2.6)))
		_crystal.position = _crystal_base + Vector2(0, sin(_t * 1.2) * 3.0)
		_glow.position = _crystal.position
		_update_hand_arcs()
		_glow.modulate.a = 0.45 + 0.2 * sin(_t * 5.0)
	var target := _pick_target()
	if target == null:
		_beam.visible = false
		_beam_glow.visible = false
		_set_shock_loop(false)
		return
	if not _beam.visible:
		Sfx.play("crystal_shoot", -8.0, 0.05)   ## "Jelly Beam" (Freesound 127847, CC0) ao ligar o raio (usuário 14/12)
	_set_shock_loop(true)
	## raio constante: dano aos poucos
	var mult := boss_mult if target is NightKing else 1.0
	target.take_damage(DPS * mult * delta, false, target.get("crystal_resist") if target.get("crystal_resist") != null else -1.0)
	## choque: continua tirando vida um pouco depois que o raio sai (raiozinhos girando)
	if is_instance_valid(target) and target.has_method("apply_shock"):
		target.apply_shock(SHOCK_DPS * mult, SHOCK_TIME)
	_update_beam(target, delta)

var _shock_loop: AudioStreamPlayer = null

## Choque contínuo enquanto o raio está ligado ("Electric Zap Loop", Freesound 531421, CC0).
func _set_shock_loop(on: bool) -> void:
	if on and _shock_loop == null:
		var s: AudioStreamWAV = (load("res://sfx/crystal_loop.wav") as AudioStreamWAV).duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
		_shock_loop = AudioStreamPlayer.new()
		_shock_loop.stream = s
		_shock_loop.volume_db = -14.0
		add_child(_shock_loop)
	if _shock_loop == null:
		return
	if on and not _shock_loop.playing:
		_shock_loop.play()
	elif not on and _shock_loop.playing:
		_shock_loop.stop()

func _update_beam(target: Node2D, delta: float) -> void:
	if not is_instance_valid(target):
		return
	var from := _crystal.position
	var aim: Vector2 = target.body_center() if target.has_method("body_center") else target.global_position + Vector2(0, -20)
	var to := to_local(aim)
	_beam_t -= delta
	if _beam_t <= 0.0 or not _beam.visible:
		_beam_t = 0.05      ## o raio "treme" (zigue-zague novo) 20× por segundo
		var pts := PackedVector2Array()
		var n := maxi(4, int(from.distance_to(to) / 18.0))
		var nrm := (to - from).normalized().orthogonal()
		for i in n + 1:
			var f := float(i) / n
			var off := 0.0 if (i == 0 or i == n) else randf_range(-6.0, 6.0)
			pts.append(from.lerp(to, f) + nrm * off)
		_beam.points = pts
		_beam_glow.points = pts
	_beam.visible = true
	_beam_glow.visible = true
	_beam_glow.width = 8.0 + 3.0 * sin(_t * 30.0)


## Raiozinhos tremendo das duas mãos até o cristal (sempre ligados: o mago alimenta o cristal).
func _update_hand_arcs() -> void:
	if int(_t * 20.0) == int((_t - get_process_delta_time()) * 20.0):
		return   ## redesenha o zigue-zague 20× por segundo
	var to := _crystal.position + Vector2(0, 8)
	for i in _hand_arcs.size():
		var from: Vector2 = _hands[i]
		var pts := PackedVector2Array()
		var n := 5
		var nrm := (to - from).normalized().orthogonal()
		for j in n + 1:
			var f := float(j) / n
			var off := 0.0 if (j == 0 or j == n) else randf_range(-3.5, 3.5)
			pts.append(from.lerp(to, f) + nrm * off)
		for l in _hand_arcs[i]:
			l.points = pts
			l.visible = randf() > 0.12   ## pisca de leve, como eletricidade
