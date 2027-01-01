class_name GearIcon
extends Control

## Drawn icons for gear that has no picture of its own.

var kind := "pack"
const INK := Color(0.16, 0.24, 0.29)
const TEAL := Color(0.20, 0.55, 0.52)
const TEAL_D := Color(0.13, 0.42, 0.42)
const CORAL := Color(0.95, 0.51, 0.39)
const GOLD := Color(0.94, 0.72, 0.26)
const CREAM := Color(0.99, 0.96, 0.89)
const WOOD := Color(0.52, 0.37, 0.23)
const GREEN := Color(0.38, 0.66, 0.42)

func _rr(r: Rect2, fill: Color, oc: Color = INK, w: float = 2.0) -> void:
	draw_rect(r, fill, true)
	draw_rect(r, oc, false, w)

func _co(c: Vector2, rad: float, fill: Color, oc: Color = INK, w: float = 2.0) -> void:
	draw_circle(c, rad, fill)
	draw_arc(c, rad, 0.0, TAU, 28, oc, w, true)

func _poly(pts: PackedVector2Array, fill: Color, oc: Color = INK, w: float = 2.0) -> void:
	draw_colored_polygon(pts, fill)
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, oc, w, true)

func _draw() -> void:
	# All icons authored in a 52×52 box, then scaled to the slot.
	var sc: float = size.x / 52.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(sc, sc))
	match kind:
		"camera":
			_rr(Rect2(6, 17, 40, 25), TEAL)
			_rr(Rect2(15, 11, 13, 8), TEAL_D)
			_co(Vector2(26, 30), 10, CREAM)
			_co(Vector2(26, 30), 5, TEAL_D)
			draw_circle(Vector2(40, 22), 2.6, GOLD)
		"tank":
			_rr(Rect2(19, 15, 14, 29), TEAL)
			draw_rect(Rect2(19, 36, 14, 4), GOLD, true)
			_rr(Rect2(23, 8, 6, 8), Color(0.7, 0.72, 0.74))
			draw_line(Vector2(26, 8), Vector2(26, 4), INK, 2.0)
		"fins":
			_poly(PackedVector2Array([Vector2(16, 12), Vector2(28, 12), Vector2(33, 46), Vector2(11, 46)]), CORAL)
			_rr(Rect2(16, 9, 12, 7), CORAL.darkened(0.12))
		"journal":
			_rr(Rect2(12, 8, 28, 36), TEAL)
			draw_rect(Rect2(16, 11, 23, 30), CREAM, true)
			for i in 4:
				draw_line(Vector2(19, 18 + i * 6), Vector2(35, 18 + i * 6), INK.lerp(CREAM, 0.45), 1.5)
			draw_rect(Rect2(33, 6, 5, 15), CORAL, true)
		"guitar":
			_co(Vector2(24, 35), 11, CORAL)
			_co(Vector2(24, 27), 7.5, CORAL)
			draw_circle(Vector2(24, 34), 3.5, INK)
			_rr(Rect2(21.5, 7, 5, 19), WOOD)
			_rr(Rect2(19, 4, 9, 5), INK, INK)
		"mango":
			_co(Vector2(25, 29), 13, GOLD)
			draw_circle(Vector2(30, 24), 5.5, CORAL.lerp(GOLD, 0.2))
			_poly(PackedVector2Array([Vector2(24, 16), Vector2(33, 11), Vector2(28, 19)]), GREEN)
		"bottle":
			_rr(Rect2(20, 17, 12, 25), Color(0.55, 0.82, 0.95))
			_rr(Rect2(23, 9, 6, 9), CREAM)
			draw_rect(Rect2(22, 6, 8, 3.5), CORAL, true)
		_:
			_rr(Rect2(12, 15, 28, 29), TEAL)
			_rr(Rect2(18, 8, 16, 11), TEAL_D)
			_rr(Rect2(22, 26, 8, 12), GOLD)
