extends Node2D
## Vento gelado da partida: véu de neve rasteira e flocos cruzando o mapa em rajadas; o som sobe e desce junto
## (`Sfx.set_wind`). Começa com uma rajada forte e depois fica fraco, para não atrapalhar a leitura do mapa.

const Z := 15   ## por cima de torres e personagens; embaixo de projéteis (20), barras de vida (30) e menus
const OPENING := 2.5   ## s de rajada forte no começo
const MIST := "
shader_type canvas_item;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec2 center = vec2(0.0);
uniform float gust = 0.5;
uniform float clock = 0.0;
uniform vec2 area = vec2(1700.0, 1000.0);
const float PX = 4.0;   // mesmo pixel do fundo do mapa
void fragment() {
	vec2 cell = floor((center + (UV - 0.5) * area) / PX);
	vec2 w = cell * PX;
	w.y -= w.x * 0.10;   // desce um pouco enquanto cruza
	float big = texture(noise, vec2(w.x / 1900.0 - clock * 0.20, w.y / 560.0 + sin(w.x * 0.004 + clock * 0.6) * 0.05)).r;
	float small = texture(noise, vec2(w.x / 800.0 - clock * 0.55, w.y / 170.0 + big * 0.6)).r;
	float d = big * 0.60 + small * 0.40;
	float k = smoothstep(mix(0.62, 0.42, gust), mix(0.92, 0.76, gust), d);
	k = floor(k * 5.0 + mod(cell.x + cell.y, 2.0) * 0.5) / 5.0;
	COLOR = vec4(mix(vec3(0.50, 0.76, 0.98), vec3(0.90, 0.98, 1.0), small), clamp(k, 0.0, 1.0) * mix(0.22, 0.36, gust));
}"

var _mist: Sprite2D
var _mat: ShaderMaterial
var _flakes: Array[CPUParticles2D] = []
var _clock := 0.0
var _t := 0.0
var _phase := randf() * 100.0

func _ready() -> void:
	z_index = Z
	_mist = Sprite2D.new()
	_mist.texture = _dot()
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = MIST
	_mat.set_shader_parameter("noise", preload("res://fx/wind_noise.png"))
	_mist.material = _mat
	add_child(_mist)
	_flakes = [_emitter(100, 4.0, 240.0, 420.0), _emitter(14, 8.0, 320.0, 500.0)]
	get_viewport().size_changed.connect(_fit)
	_fit()
	Sfx.play_wind()
	_process(0.0)

## Cobre a tela toda, de qualquer formato, com folga (a câmera tem zoom: medidas no mundo).
func _fit() -> void:
	var cam := get_viewport().get_camera_2d()
	var area := get_viewport_rect().size / (cam.zoom if cam else Vector2.ONE) + Vector2(80, 80)
	_mist.scale = area
	_mat.set_shader_parameter("area", area)
	for f in _flakes:
		f.position = Vector2(-area.x * 0.28, -40.0)   ## nasce antes e atravessa a tela
		f.emission_rect_extents = area / 2.0

## 0 (calmaria) a 1 (forte): abre forte e depois varia, sem período evidente.
func _gust() -> float:
	var calm := clampf(0.38 + 0.30 * sin((_t + _phase) * 0.62) + 0.18 * sin((_t + _phase) * 1.45 + 1.0), 0.08, 0.65)
	return lerpf(0.8, calm, smoothstep(OPENING, OPENING + 3.0, _t))

func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_2d()
	if cam:
		global_position = cam.get_screen_center_position()
	var gust := _gust()
	_clock += delta * lerpf(0.8, 1.35, gust)
	_mat.set_shader_parameter("gust", gust)
	_mat.set_shader_parameter("clock", _clock)
	_mat.set_shader_parameter("center", global_position)
	for f in _flakes:
		f.modulate.a = 0.25 + 0.5 * gust
		f.speed_scale = 0.7 + 0.6 * gust
	Sfx.set_wind(gust)

func _emitter(amount: int, size: float, vmin: float, vmax: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = _dot()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.amount = amount
	p.lifetime = 2.4
	p.preprocess = 2.4
	p.randomness = 0.5
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = Vector2(1.0, 0.16)
	p.spread = 9.0
	p.gravity = Vector2(0, 18)
	p.orbit_velocity_min = -0.015   ## ondulam em vez de ir retos
	p.orbit_velocity_max = 0.015
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.scale_amount_min = size
	p.scale_amount_max = size
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color.WHITE)
	fade.add_point(0.75, Color.WHITE)
	p.color_ramp = fade
	add_child(p)
	return p

func _dot() -> Texture2D:
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.95, 0.985, 1.0, 0.9))
	return ImageTexture.create_from_image(img)
