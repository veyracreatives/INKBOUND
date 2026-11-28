class_name Shapes
extends RefCounted
## Small geometry helpers shared by the drawing code.


## Teardrop with its tip pointing up. c is the centre of the round part.
static func drop(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(c + Vector2(0, -r * 1.7))
	for k in range(13):
		var a := deg_to_rad(-30.0 + 240.0 * k / 12.0)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


static func ellipse(c: Vector2, rx: float, ry: float, n: int = 20) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		var a := TAU * k / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func star(c: Vector2, r: float, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 11:
		var a := rot - PI * 0.5 + PI * k / 5.0
		var rr := r if k % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts
