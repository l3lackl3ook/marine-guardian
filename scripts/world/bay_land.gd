class_name BayLand

## The shape of Banhad Bay: a level town, a beach that runs out under the sea, a
## floor of low dunes and a few sandy islets. Whatever stands, lies or walks on
## the ground asks here, and `Terrain` draws and carries the same numbers.

const WATER := -0.25
const FLOOR := -8.0
## The level town ends at these lines. The beach needs `RUN` metres from there
## to the floor.
const HALF_WIDE := 58.0
const FRONT := 4.0
const BACK := -64.0
const RUN := 24.0
const SIDE_RUN := 20.0
const BACK_RUN := 18.0
const DUNES := 0.55

## Height by metres down the beach: a shallow shelf to wade on, then a drop.
const BEACH := [
	Vector2(0.0, 0.0), Vector2(2.2, -0.11), Vector2(4.0, -0.30), Vector2(7.0, -0.66), Vector2(10.5, -1.30),
	Vector2(14.0, -2.65), Vector2(18.0, -5.05), Vector2(21.5, -7.15), Vector2(24.0, -8.0),
]
## The same for an islet, by share of its radius.
const ISLET := [
	Vector2(0.0, 1.25), Vector2(0.35, 1.10), Vector2(0.62, 0.52), Vector2(0.82, -0.02), Vector2(1.0, -0.50),
	Vector2(1.3, -1.35), Vector2(1.7, -3.9), Vector2(2.15, -7.2), Vector2(2.5, -8.0),
]

## Middle and radius of every islet: x, z, radius.
static var islets: Array[Vector3] = []

static var _beach := _table(BEACH, RUN)
static var _islet := _table(ISLET, 2.5)
static var _noise := _make_noise()


static func height(x: float, z: float) -> float:
	var out := Vector2(maxf(absf(x) - HALF_WIDE, 0.0) / SIDE_RUN, maxf(maxf(z - FRONT, 0.0) / RUN, maxf(BACK - z, 0.0) / BACK_RUN))
	var down := out.length() * RUN
	if down <= 0.0:
		return 0.0
	down += _noise.get_noise_2d(x * 0.9, z * 0.35) * 3.4 * smoothstep(0.0, 6.0, down) * smoothstep(RUN, RUN * 0.7, down)
	var y := _read(_beach, down / RUN)
	y -= DUNES * smoothstep(RUN * 0.72, RUN * 1.15, down) * (0.5 + 0.5 * _dune(x, z))
	for islet in islets:
		var off := Vector2(x - islet.x, z - islet.y)
		var share := off.length() / islet.z
		if share < 2.8:
			share *= 1.0 + 0.16 * _noise.get_noise_2d(off.x * 3.0 / islet.z * 6.0 + islet.x, off.y * 3.0 / islet.z * 6.0)
			y = maxf(y, _read(_islet, share / 2.5))
	return y


## How much of the ground here is beach sand rather than town earth, 0 to 1.
static func sandy(x: float, z: float) -> float:
	return maxf(smoothstep(51.0, 58.0, absf(x)), maxf(smoothstep(-3.0, 3.0, z), 1.0 - smoothstep(-64.0, -57.0, z)))


static func _dune(x: float, z: float) -> float:
	return _noise.get_noise_2d(x * 1.5 + 300.0, z * 2.6)


static func _make_noise() -> FastNoiseLite:
	var made := FastNoiseLite.new()
	made.seed = 21
	made.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	made.frequency = 0.03
	made.fractal_octaves = 2
	return made


## Smooth curve through the points, read out at even steps.
static func _table(points: Array, reach: float) -> PackedFloat32Array:
	var curve := Curve.new()
	curve.min_value = -10.0
	curve.max_value = 5.0
	curve.bake_resolution = 512
	for i in points.size():
		var here: Vector2 = points[i]
		var before: Vector2 = points[maxi(i - 1, 0)]
		var after: Vector2 = points[mini(i + 1, points.size() - 1)]
		var slope := (after.y - before.y) / maxf(after.x - before.x, 0.001) * reach
		if i == 0 or i == points.size() - 1:
			slope = 0.0
		curve.add_point(Vector2(here.x / reach, here.y), slope, slope)
	var made := PackedFloat32Array()
	for i in 513:
		made.append(curve.sample(i / 512.0))
	return made


static func _read(table: PackedFloat32Array, share: float) -> float:
	var at := clampf(share, 0.0, 1.0) * 512.0
	var low := mini(int(at), 511)
	return lerpf(table[low], table[low + 1], at - low)
