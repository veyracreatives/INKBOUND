class_name Hazard
extends RefCounted
## BLOT: a spiky ink blob. Touching it ends the run. Some drift back and forth (move).
## ERASER: patrols a visible rail, erases any ink it touches and ends the run on contact.
## SPINNER: two blots on a rotating arm around a pivot. Touching a blot ends the run.
## PLANE: a paper plane that swoops across the gap now and then and cuts the ink it
##        crosses (it never hurts Inky, but the road has to be redrawn).

enum Type { BLOT, ERASER, SPINNER, PLANE }

var type := Type.BLOT
var pos := Vector2.ZERO
var radius := 32.0
var size := Vector2(84, 46)
var x_min := 0.0
var x_max := 0.0
var speed := 0.0
var phase := 0.0
var dir := 1.0
## Drifting blot: home position and how far it swings (0 = still).
var home := Vector2.ZERO
var move := Vector2.ZERO
## Spinner: arm length (pivot to each blot).
var arm := 0.0
## Plane: seconds flying across, seconds resting off screen, and the clock.
var fly_time := 1.6
var rest := 2.0
var clock := 0.0
## Shown once per hazard ("CLOSE ONE!").
var near_done := false


func update(delta: float) -> void:
	match type:
		Type.ERASER:
			var span := maxf(1.0, x_max - x_min)
			phase += dir * speed * delta / span
			if phase > 1.0:
				phase = 1.0
				dir = -1.0
			elif phase < 0.0:
				phase = 0.0
				dir = 1.0
			pos.x = lerpf(x_min, x_max, smoothstep(0.0, 1.0, phase))
		Type.BLOT:
			if move != Vector2.ZERO:
				phase += speed * delta
				pos = home + move * sin(phase)
		Type.SPINNER:
			phase += speed * delta
		Type.PLANE:
			clock = fposmod(clock + delta, fly_time + rest)
			var k := clock / fly_time
			pos.x = lerpf(x_min, x_max, k) if k <= 1.0 else x_min - 200.0


## True while the plane is crossing (it cuts ink only then).
func flying() -> bool:
	return type == Type.PLANE and clock <= fly_time


## Seconds until the plane next sets off (for the warning arrow), or -1 while flying.
func plane_warning() -> float:
	if type != Type.PLANE or flying():
		return -1.0
	return fly_time + rest - clock


## The two blots of a spinner.
func spinner_ends() -> Array:
	var d := Vector2(cos(phase), sin(phase)) * arm
	return [home + d, home - d]


## How far around pos this hazard can reach (for keeping clear of it).
func danger_radius() -> float:
	match type:
		Type.BLOT:
			return radius + move.length()
		Type.SPINNER:
			return arm + radius
	return radius


## Lethal hazards only (planes never hurt Inky).
func hits_circle(c: Vector2, r: float) -> bool:
	match type:
		Type.BLOT:
			return c.distance_to(pos) < radius + r
		Type.SPINNER:
			for e in spinner_ends():
				if c.distance_to(e) < radius + r:
					return true
			return false
		Type.PLANE:
			return false
	var h := size * 0.5
	var q := Vector2(clampf(c.x, pos.x - h.x, pos.x + h.x), clampf(c.y, pos.y - h.y, pos.y + h.y))
	return q.distance_to(c) < r


## Distance from c to the nearest dangerous edge (for near misses).
func gap_to(c: Vector2) -> float:
	match type:
		Type.BLOT:
			return c.distance_to(pos) - radius
		Type.SPINNER:
			var ends := spinner_ends()
			return minf(c.distance_to(ends[0]), c.distance_to(ends[1])) - radius
		Type.PLANE:
			return INF
	var h := size * 0.5
	var q := Vector2(clampf(c.x, pos.x - h.x, pos.x + h.x), clampf(c.y, pos.y - h.y, pos.y + h.y))
	return q.distance_to(c)


func touches_point(p: Vector2, pad: float) -> bool:
	match type:
		Type.BLOT:
			return p.distance_to(pos) < radius + pad
		Type.SPINNER:
			for e in spinner_ends():
				if p.distance_to(e) < radius + pad:
					return true
			return false
		Type.PLANE:
			if not flying():
				return false
	var h := size * 0.5 + Vector2(pad, pad)
	return absf(p.x - pos.x) < h.x and absf(p.y - pos.y) < h.y
