@tool
class_name DaySky
extends Node3D

## The light of the bay for every hour: sky, sun or moon, haze and exposure.
## Everything that shines only in the dark joins the group "night_light".

const SUNRISE := 6.2
const SUNSET := 18.5
## A thin moon hangs over the sea all night.
const TO_MOON := Vector3(-0.50, 0.46, 0.73)

## Keys through one day. Colours in between are mixed.
const KEYS := [
	{"hour": 0.0, "zenith": Color(0.020, 0.040, 0.115), "horizon": Color(0.070, 0.135, 0.255), "sea": Color(0.020, 0.060, 0.115),
		"cloud_lit": Color(0.155, 0.205, 0.330), "cloud_shade": Color(0.055, 0.085, 0.165),
		"light": Color(0.56, 0.70, 1.0), "energy": 0.34, "ambient": Color(0.25, 0.37, 0.62), "fill": 0.62},
	{"hour": 4.9, "zenith": Color(0.030, 0.060, 0.160), "horizon": Color(0.140, 0.190, 0.330), "sea": Color(0.030, 0.080, 0.150),
		"cloud_lit": Color(0.22, 0.26, 0.40), "cloud_shade": Color(0.07, 0.10, 0.20),
		"light": Color(0.56, 0.70, 1.0), "energy": 0.24, "ambient": Color(0.27, 0.36, 0.58), "fill": 0.60},
	{"hour": 5.8, "zenith": Color(0.11, 0.20, 0.44), "horizon": Color(0.86, 0.54, 0.47), "sea": Color(0.18, 0.28, 0.42),
		"cloud_lit": Color(1.0, 0.62, 0.52), "cloud_shade": Color(0.34, 0.32, 0.50),
		"light": Color(1.0, 0.56, 0.42), "energy": 0.0, "ambient": Color(0.52, 0.50, 0.66), "fill": 0.72},
	{"hour": 6.9, "zenith": Color(0.20, 0.44, 0.76), "horizon": Color(1.0, 0.78, 0.58), "sea": Color(0.22, 0.46, 0.60),
		"cloud_lit": Color(1.0, 0.86, 0.72), "cloud_shade": Color(0.66, 0.60, 0.70),
		"light": Color(1.0, 0.76, 0.52), "energy": 0.95, "ambient": Color(0.72, 0.72, 0.80), "fill": 0.78},
	{"hour": 8.6, "zenith": Color(0.15, 0.46, 0.82), "horizon": Color(0.80, 0.90, 0.93), "sea": Color(0.14, 0.50, 0.62),
		"cloud_lit": Color(1.0, 0.98, 0.94), "cloud_shade": Color(0.68, 0.78, 0.89),
		"light": Color(1.0, 0.91, 0.76), "energy": 1.05, "ambient": Color(0.72, 0.82, 0.92), "fill": 0.62},
	{"hour": 12.4, "zenith": Color(0.11, 0.42, 0.80), "horizon": Color(0.72, 0.88, 0.95), "sea": Color(0.09, 0.46, 0.62),
		"cloud_lit": Color(1.0, 1.0, 1.0), "cloud_shade": Color(0.66, 0.79, 0.90),
		"light": Color(1.0, 0.96, 0.87), "energy": 1.02, "ambient": Color(0.70, 0.83, 0.95), "fill": 0.58},
	{"hour": 15.8, "zenith": Color(0.14, 0.44, 0.78), "horizon": Color(0.86, 0.90, 0.88), "sea": Color(0.12, 0.46, 0.58),
		"cloud_lit": Color(1.0, 0.97, 0.90), "cloud_shade": Color(0.70, 0.76, 0.86),
		"light": Color(1.0, 0.89, 0.71), "energy": 1.04, "ambient": Color(0.72, 0.80, 0.90), "fill": 0.62},
	{"hour": 17.5, "zenith": Color(0.20, 0.36, 0.62), "horizon": Color(1.0, 0.70, 0.42), "sea": Color(0.30, 0.38, 0.46),
		"cloud_lit": Color(1.0, 0.76, 0.52), "cloud_shade": Color(0.60, 0.48, 0.58),
		"light": Color(1.0, 0.68, 0.40), "energy": 1.05, "ambient": Color(0.74, 0.66, 0.72), "fill": 0.74},
	{"hour": 18.5, "zenith": Color(0.13, 0.17, 0.40), "horizon": Color(0.97, 0.45, 0.34), "sea": Color(0.22, 0.20, 0.34),
		"cloud_lit": Color(1.0, 0.50, 0.42), "cloud_shade": Color(0.32, 0.24, 0.42),
		"light": Color(1.0, 0.46, 0.34), "energy": 0.0, "ambient": Color(0.54, 0.46, 0.64), "fill": 0.72},
	{"hour": 19.3, "zenith": Color(0.035, 0.065, 0.185), "horizon": Color(0.260, 0.215, 0.360), "sea": Color(0.035, 0.080, 0.150),
		"cloud_lit": Color(0.32, 0.27, 0.42), "cloud_shade": Color(0.08, 0.10, 0.21),
		"light": Color(0.56, 0.70, 1.0), "energy": 0.26, "ambient": Color(0.28, 0.36, 0.60), "fill": 0.64},
	{"hour": 20.6, "zenith": Color(0.020, 0.040, 0.115), "horizon": Color(0.070, 0.135, 0.255), "sea": Color(0.020, 0.060, 0.115),
		"cloud_lit": Color(0.155, 0.205, 0.330), "cloud_shade": Color(0.055, 0.085, 0.165),
		"light": Color(0.56, 0.70, 1.0), "energy": 0.34, "ambient": Color(0.25, 0.37, 0.62), "fill": 0.62},
]

## Set while the camera is under water: thick blue-green haze instead of air.
var under_water := false

var environment := Environment.new()
var _light := DirectionalLight3D.new()
var _sky := ShaderMaterial.new()
var _shown_dark := -1.0


## 0 by day, 1 at night.
static func darkness(hour: float) -> float:
	return smoothstep(18.3, 19.4, hour) if hour > 12.0 else 1.0 - smoothstep(4.8, 6.0, hour)


## The direction towards the sun. It rises left of the pier, passes over the
## sea and sets on the right.
static func to_sun(hour: float) -> Vector3:
	var turn := PI * (hour - SUNRISE) / (SUNSET - SUNRISE)
	return Vector3(cos(turn), sin(turn) * 0.92, 0.46).normalized()


func _ready() -> void:
	_sky.shader = preload("res://shaders/day_sky.gdshader")
	_sky.set_shader_parameter("drift", _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.011, 4, false))
	_sky.set_shader_parameter("puff", _noise(FastNoiseLite.TYPE_CELLULAR, 0.022, 1, true))
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_sky_contribution = 0.35
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.ssao_enabled = true
	environment.ssao_radius = 1.2
	environment.ssao_intensity = 1.6
	environment.glow_enabled = not OS.has_feature("web")
	environment.glow_intensity = 0.3
	environment.glow_bloom = 0.04
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	environment.fog_enabled = true
	environment.adjustment_enabled = true
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	_light.shadow_enabled = true
	_light.shadow_blur = 1.4
	_light.directional_shadow_max_distance = 120.0
	_light.directional_shadow_blend_splits = true
	add_child(_light)
	_show_hour(9.0 if Engine.is_editor_hint() else _now())


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		_show_hour(_now())


## The clock lives in an autoload, which does not exist inside the editor.
func _now() -> float:
	return get_node("/root/GameManager").time_of_day


func _show_hour(hour: float) -> void:
	var index := 0
	while index + 1 < KEYS.size() and KEYS[index + 1]["hour"] <= hour:
		index += 1
	var from: Dictionary = KEYS[index]
	var next: Dictionary = KEYS[(index + 1) % KEYS.size()]
	var until: float = next["hour"] if index + 1 < KEYS.size() else 24.0
	var part := clampf((hour - from["hour"]) / (until - from["hour"]), 0.0, 1.0)
	var dark := darkness(hour)

	for name: String in ["zenith", "horizon", "cloud_lit", "cloud_shade"]:
		_sky.set_shader_parameter(name, _mixed(from, next, name, part))
	_sky.set_shader_parameter("far_sea", _mixed(from, next, "sea", part))
	_sky.set_shader_parameter("sun_colour", _mixed(from, next, "light", part))
	_sky.set_shader_parameter("to_sun", to_sun(hour))
	_sky.set_shader_parameter("to_moon", TO_MOON.normalized())
	_sky.set_shader_parameter("night", dark)

	var towards := to_sun(hour)
	if towards.y < 0.0 or hour > SUNSET or hour < SUNRISE - 0.4:
		towards = TO_MOON.normalized()
	towards.y = maxf(towards.y, 0.10)
	_light.look_at_from_position(Vector3.ZERO, -towards, Vector3.UP if absf(towards.y) < 0.98 else Vector3.RIGHT)
	RenderingServer.global_shader_parameter_set("sea_sun", towards)
	_light.light_color = _mixed(from, next, "light", part)
	_light.light_energy = lerpf(from["energy"], next["energy"], part)
	_light.visible = _light.light_energy > 0.01

	var haze := _mixed(from, next, "horizon", part)
	environment.ambient_light_color = _mixed(from, next, "ambient", part)
	environment.ambient_light_energy = lerpf(from["fill"], next["fill"], part)
	if under_water:
		environment.fog_light_color = Color(0.08, 0.36, 0.46).lerp(Color(0.02, 0.07, 0.14), dark)
		environment.fog_density = 0.055
		environment.fog_sky_affect = 1.0
		environment.fog_aerial_perspective = 0.0
		environment.fog_sun_scatter = 0.0
		environment.tonemap_exposure = 0.95
		environment.adjustment_saturation = 1.15
		environment.ambient_light_energy *= 0.8
	else:
		environment.fog_light_color = haze
		environment.fog_density = 0.0016
		environment.fog_sky_affect = 0.0
		environment.fog_aerial_perspective = 0.35
		environment.fog_sun_scatter = 0.12
		environment.tonemap_exposure = lerpf(1.0, 1.12, dark)
		environment.adjustment_saturation = 1.06
	# The Compatibility renderer lights the bay about 1.4 times brighter.
	if OS.has_feature("web") and not under_water:
		environment.tonemap_exposure *= 0.72
	if absf(dark - _shown_dark) > 0.004:
		_shown_dark = dark
		for lamp in get_tree().get_nodes_in_group("night_light"):
			_dim(lamp, dark)


func _mixed(from: Dictionary, next: Dictionary, key: String, part: float) -> Color:
	return (from[key] as Color).lerp(next[key], part)


## A lamp remembers its full strength the first time it is dimmed.
func _dim(lamp: Node, dark: float) -> void:
	if lamp is Light3D:
		if not lamp.has_meta("full"):
			lamp.set_meta("full", lamp.light_energy)
		lamp.light_energy = float(lamp.get_meta("full")) * dark
		lamp.visible = dark > 0.02
	elif lamp is MeshInstance3D and lamp.material_override is StandardMaterial3D:
		if not lamp.has_meta("full"):
			lamp.set_meta("full", lamp.material_override.emission_energy_multiplier)
		lamp.material_override.emission_energy_multiplier = lerpf(0.12, float(lamp.get_meta("full")), dark)


func _noise(kind: FastNoiseLite.NoiseType, frequency: float, octaves: int, inverted: bool) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = kind
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	noise.seed = 11
	var made := NoiseTexture2D.new()
	made.width = 512
	made.height = 512
	made.seamless = true
	made.invert = inverted
	made.noise = noise
	return made
