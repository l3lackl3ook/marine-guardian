class_name Sea

## One sea for everything it touches. Hulls and swimmers ride the same waves
## that are drawn, and one current carries divers, weed, bubbles and fish.
## `shaders/sea.gdshaderinc` holds the same sums on the same clock: change both.

const NEAR_SHORE := 0.055
const OPEN_WATER := 0.135
## Metres seaward of the beach over which the swell grows to its full height.
const GROWS := 55.0
const FLATTENS := 0.006

static var clock := 0.0
static var eye := Vector3.ZERO
static var shore := 8.0


static func tick(delta: float, camera: Camera3D) -> void:
	clock += delta
	if camera:
		eye = camera.global_position
	RenderingServer.global_shader_parameter_set("sea_clock", clock)
	RenderingServer.global_shader_parameter_set("sea_shore", shore)


## Height of the surface above its resting level.
static func height(x: float, z: float) -> float:
	var sum := sin(x * 0.23 + z * 0.41 + clock * 1.05) * 0.5 \
		+ sin(x * -0.37 + z * 0.29 + clock * 0.83) * 0.3 \
		+ sin(x * 0.11 - z * 0.17 + clock * 0.61) * 0.6
	var size := lerpf(NEAR_SHORE, OPEN_WATER, smoothstep(shore, shore + GROWS, z))
	return sum * size * exp(-Vector2(x - eye.x, z - eye.z).length() * FLATTENS)


## Metres per second the water itself moves: a surge toward and away from the
## beach, a slower swing across it and hardly any drift.
static func current(at: Vector3) -> Vector3:
	var surge := sin(clock * 0.85 + at.x * 0.10 + at.z * 0.16)
	var swing := sin(clock * 0.37 + at.x * 0.07 - at.z * 0.05)
	var lift := sin(clock * 0.52 + at.x * 0.21 + at.z * 0.13)
	return Vector3(0.03 + 0.10 * surge + 0.13 * swing, 0.05 * lift, 0.02 + 0.30 * surge - 0.05 * swing)
