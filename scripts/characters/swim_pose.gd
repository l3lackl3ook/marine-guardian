class_name SwimPose

## How a swimmer lies in the water: upright with his head out while he treads,
## stretched out around the chest along his course once he swims.

const CHEST := Vector3(0.0, 1.1, 0.0)
## Metres from the water surface down to the feet of an upright body, treading
## with the head out, and stroking forward with only head and back awash.
const TREAD_DRAFT := 1.42
const STROKE_DRAFT := 1.31
## How far he lifts his chest while he strokes along the surface.
const BREAST_UP := 0.24
## Radians a full turn rolls him over to the inside.
const BANK := 0.55


static func draft(speed: float) -> float:
	return lerpf(TREAD_DRAFT, STROKE_DRAFT, clampf(speed / 1.6, 0.0, 1.0))


## Place of a model inside its body. `lying` 0 stands and tilts about the feet
## by `lean`, 1 points head first along `pitch`. `turning` is 1 in a hard left.
static func lay(yaw: float, lying: float, pitch: float, turning: float, lean := Vector3.ZERO) -> Transform3D:
	var flat := smoothstep(0.0, 1.0, lying)
	var tilt := lerpf(lean.x, pitch - PI * 0.5, flat)
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt) \
		* Basis(Vector3.BACK, lean.z * (1.0 - flat)) * Basis(Vector3.UP, -turning * BANK * flat)
	return Transform3D(turn, (CHEST - turn * CHEST) * flat)
