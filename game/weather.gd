class_name Weather
extends Node2D
## Screen-space weather drawn over the world: petals, desert dust, snow, bubbles,
## embers, candy sprinkles, ghostly wisps, steam puffs, rain (with lightning flashes) and
## twinkling stars, plus fireflies at night. Particles scroll with the camera for depth.

class Flake:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var size := 4.0
	var spin := 0.0
	var phase := 0.0
	var kind := ""
	var depth := 0.5

const COUNT := 46

var kind := "petals"
var night := 0.0
var flakes: Array[Flake] = []
var _t := 0.0
var _last_cam := 0.0
var _has_cam := false


func set_state(new_kind: String, night_amount: float) -> void:
	kind = new_kind
	night = night_amount


func advance(delta: float, cam_y: float) -> void:
	_t += delta
	var vs := get_viewport_rect().size
	var dy := 0.0
	if _has_cam:
		dy = cam_y - _last_cam
	_last_cam = cam_y
	_has_cam = true
	while flakes.size() < COUNT:
		flakes.append(_spawn(vs, true))
	for i in flakes.size():
		var f := flakes[i]
		f.pos += f.vel * delta
		f.pos.y -= dy * f.depth
		f.pos.x += sin(_t * 1.5 + f.phase) * 12.0 * delta
		f.spin += delta * 2.0
		if f.pos.y > vs.y + 40.0 or f.pos.y < -60.0 or f.pos.x < -60.0 or f.pos.x > vs.x + 60.0:
			flakes[i] = _spawn(vs, false)
	queue_redraw()


func _spawn(vs: Vector2, anywhere: bool) -> Flake:
	var f := Flake.new()
	var k := kind
	if night > 0.5 and randf() < 0.35:
		k = "fireflies"
	f.kind = k
	f.depth = randf_range(0.2, 0.9)
	f.phase = randf() * TAU
	f.spin = randf() * TAU
	var x := randf_range(-20.0, vs.x + 20.0)
	var y := randf_range(0.0, vs.y) if anywhere else -30.0
	match k:
		"petals":
			f.vel = Vector2(randf_range(10.0, 40.0), randf_range(40.0, 80.0))
			f.size = randf_range(4.0, 7.0)
		"dust":
			f.vel = Vector2(randf_range(120.0, 220.0), randf_range(-10.0, 15.0))
			f.size = randf_range(10.0, 26.0)
			if not anywhere:
				x = -40.0
				y = randf_range(0.0, vs.y)
		"snow":
			f.vel = Vector2(randf_range(-10.0, 10.0), randf_range(50.0, 110.0))
			f.size = randf_range(2.5, 5.5)
		"bubbles":
			f.vel = Vector2(randf_range(-8.0, 8.0), randf_range(-70.0, -35.0))
			f.size = randf_range(4.0, 10.0)
			if not anywhere:
				y = vs.y + 30.0
		"embers":
			f.vel = Vector2(randf_range(-15.0, 15.0), randf_range(-90.0, -45.0))
			f.size = randf_range(2.0, 4.5)
			if not anywhere:
				y = vs.y + 30.0
		"sprinkles":
			f.vel = Vector2(randf_range(-15.0, 15.0), randf_range(50.0, 95.0))
			f.size = randf_range(5.0, 8.0)
		"wisps":
			f.vel = Vector2(randf_range(-10.0, 10.0), randf_range(-28.0, -10.0))
			f.size = randf_range(3.0, 6.0)
			if not anywhere:
				y = vs.y + 30.0
		"steam":
			f.vel = Vector2(randf_range(-12.0, 12.0), randf_range(-55.0, -30.0))
			f.size = randf_range(14.0, 30.0)
			if not anywhere:
				y = vs.y + 40.0
		"rain":
			f.vel = Vector2(-90.0, randf_range(780.0, 980.0))
			f.size = randf_range(14.0, 24.0)
		"stars":
			f.vel = Vector2(randf_range(-4.0, 4.0), randf_range(4.0, 14.0))
			f.size = randf_range(1.5, 4.0)
		_:
			f.vel = Vector2(randf_range(-20.0, 20.0), randf_range(-20.0, 20.0))
			f.size = randf_range(2.5, 4.0)
	f.pos = Vector2(x, y)
	return f


func _draw() -> void:
	if kind == "rain":
		# Now and then the storm flashes.
		var fl := fposmod(_t, 6.7)
		if fl < 0.09 or (fl > 0.16 and fl < 0.22):
			draw_rect(get_viewport_rect(), Color(1, 1, 0.95, 0.16))
	for f in flakes:
		var a := 0.35 + 0.5 * f.depth
		match f.kind:
			"petals":
				var dir := Vector2(cos(f.spin), sin(f.spin)) * f.size
				draw_line(f.pos - dir, f.pos + dir, Color(1.0, 0.72, 0.84, a), f.size * 0.9, true)
			"dust":
				draw_line(f.pos, f.pos - Vector2(f.size, 0), Color(1.0, 0.9, 0.7, a * 0.5), 2.5, true)
			"snow":
				draw_circle(f.pos, f.size, Color(1, 1, 1, a))
			"bubbles":
				draw_arc(f.pos, f.size, 0.0, TAU, 16, Color(0.85, 1.0, 1.0, a), 1.8, true)
				draw_circle(f.pos + Vector2(-f.size * 0.3, -f.size * 0.3), f.size * 0.22, Color(1, 1, 1, a))
			"embers":
				var fl := 0.6 + 0.4 * sin(_t * 9.0 + f.phase)
				draw_circle(f.pos, f.size * 2.2, Color(1.0, 0.5, 0.2, 0.18 * fl))
				draw_circle(f.pos, f.size, Color(1.0, 0.75, 0.35, a * fl))
			"sprinkles":
				var cols := [Color("#ff5fa8"), Color("#ffd23f"), Color("#5fd0ff"), Color("#7ad94f"), Color("#b07cff"), Color.WHITE]
				var sc: Color = cols[int(f.phase * 10.0) % cols.size()]
				var sd := Vector2(cos(f.spin), sin(f.spin)) * f.size * 0.5
				draw_line(f.pos - sd, f.pos + sd, Color(sc, a), 3.5, true)
			"wisps":
				var wg := 0.5 + 0.5 * sin(_t * 2.0 + f.phase)
				draw_circle(f.pos, f.size * 3.0, Color(0.55, 1.0, 0.9, 0.12 * wg))
				draw_circle(f.pos, f.size, Color(0.8, 1.0, 0.95, a * (0.4 + 0.5 * wg)))
			"steam":
				var grow := 1.0 + 0.3 * sin(_t + f.phase)
				draw_circle(f.pos, f.size * grow, Color(1.0, 0.98, 0.92, 0.12 * a))
				draw_circle(f.pos + Vector2(f.size * 0.4, -f.size * 0.2), f.size * 0.6 * grow, Color(1, 1, 1, 0.1 * a))
			"rain":
				var rd := f.vel.normalized() * f.size
				draw_line(f.pos, f.pos - rd, Color(0.85, 0.9, 1.0, 0.35 * a + 0.1), 2.0, true)
			"stars":
				var tw := 0.4 + 0.6 * absf(sin(_t * 2.2 + f.phase * 3.0))
				var sz := f.size * (0.7 + 0.5 * tw)
				draw_line(f.pos - Vector2(sz * 1.8, 0), f.pos + Vector2(sz * 1.8, 0), Color(1, 1, 0.9, 0.6 * tw), 1.5, true)
				draw_line(f.pos - Vector2(0, sz * 1.8), f.pos + Vector2(0, sz * 1.8), Color(1, 1, 0.9, 0.6 * tw), 1.5, true)
				draw_circle(f.pos, sz * 0.6, Color(1, 1, 0.95, tw))
			_:
				var glow := 0.5 + 0.5 * sin(_t * 3.0 + f.phase)
				draw_circle(f.pos, f.size * 3.0, Color(0.9, 1.0, 0.5, 0.15 * glow))
				draw_circle(f.pos, f.size, Color(1.0, 1.0, 0.7, 0.9 * glow))
