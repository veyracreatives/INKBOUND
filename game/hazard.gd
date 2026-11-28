class_name Hazard
extends RefCounted
## BLOT: a still, spiky ink blob. Touching it ends the run.
## ERASER: patrols a visible rail, erases any ink it touches and ends the run on contact.

enum Type { BLOT, ERASER }

var type := Type.BLOT
var pos := Vector2.ZERO
var radius := 32.0
var size := Vector2(84, 46)
var x_min := 0.0
var x_max := 0.0
var speed := 0.0
var phase := 0.0
var dir := 1.0


func update(delta: float) -> void:
	if type != Type.ERASER:
		return
	var span := maxf(1.0, x_max - x_min)
	phase += dir * speed * delta / span
	if phase > 1.0:
		phase = 1.0
		dir = -1.0
	elif phase < 0.0:
		phase = 0.0
		dir = 1.0
	pos.x = lerpf(x_min, x_max, smoothstep(0.0, 1.0, phase))


func hits_circle(c: Vector2, r: float) -> bool:
	if type == Type.BLOT:
		return c.distance_to(pos) < radius + r
	var h := size * 0.5
	var q := Vector2(clampf(c.x, pos.x - h.x, pos.x + h.x), clampf(c.y, pos.y - h.y, pos.y + h.y))
	return q.distance_to(c) < r


func touches_point(p: Vector2, pad: float) -> bool:
	if type == Type.BLOT:
		return p.distance_to(pos) < radius + pad
	var h := size * 0.5 + Vector2(pad, pad)
	return absf(p.x - pos.x) < h.x and absf(p.y - pos.y) < h.y
