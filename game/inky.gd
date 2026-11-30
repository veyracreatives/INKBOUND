class_name Inky
extends Node2D
## INKY, the little ink-drop hero. Drawn in code for now (placeholder for final art),
## but already has run, idle, cheer, fall and splat reactions.

enum Mode { IDLE, RUN, FALL, SPLAT, LEAP, VICTORY }

const R := 25.0
const BODY := Color("#3a7bf0")
const BODY_DARK := Color("#1d3f8f")
const EYE_DARK := Color("#1b1b2f")

var mode := Mode.IDLE
var dir := Vector2.UP
var t := 0.0
var dead_t := 0.0
var cheer_t := 0.0
## Blinks while invulnerable after a boss hit.
var flicker := false
var _look := Vector2.UP
var scarf := Color("#ff6a3d")
var scarf_dark := Color("#d9442a")
## The looks in use (shop item ids). The shop preview sets these directly.
var inky_id := ""
var ribbon_id := ""
var body := BODY
var body_dark := BODY_DARK
## Power-ups: wearing the propeller cap (flying) / inside a shield bubble.
var cap := false
var shielded := false


func _ready() -> void:
	if inky_id == "":
		inky_id = Save.equipped_id("inky")
	if ribbon_id == "":
		ribbon_id = Save.equipped_id("ribbon")
	_refresh_colors()


## Colors from the shop looks (flowing ones like Rainbow change over time).
func _refresh_colors() -> void:
	body = Shop.color(inky_id, t * 0.22)
	body_dark = Shop.dark(body)
	scarf = Shop.color(ribbon_id, t * 0.22 + 0.4)
	scarf_dark = scarf.darkened(0.25)


func reset(p: Vector2) -> void:
	position = p
	mode = Mode.IDLE
	dir = Vector2.UP
	_look = Vector2.UP
	dead_t = 0.0
	cheer_t = 0.0
	queue_redraw()


func run() -> void:
	mode = Mode.RUN


func die(reason: String) -> void:
	mode = Mode.FALL if reason == "fell" else Mode.SPLAT
	dead_t = 0.0


## Spinning battle leap (boss finishing move).
func leap() -> void:
	mode = Mode.LEAP
	flicker = false


func victory() -> void:
	mode = Mode.VICTORY
	flicker = false
	cheer_t = 99.0


func cheer() -> void:
	cheer_t = 0.55


func advance(delta: float) -> void:
	t += delta
	cheer_t = maxf(0.0, cheer_t - delta)
	if mode == Mode.FALL or mode == Mode.SPLAT:
		dead_t += delta
	_look = _look.lerp(dir, 1.0 - exp(-10.0 * delta))
	queue_redraw()


func _draw() -> void:
	_refresh_colors()
	var k := 0.0
	var scl := Vector2.ONE
	var rot := 0.0
	var off := Vector2.ZERO
	var alpha := 1.0
	var bob := 0.0
	var phase := t * 13.0
	match mode:
		Mode.RUN:
			bob = absf(sin(phase)) * 6.0
			var sq := 0.06 * cos(phase * 2.0)
			scl = Vector2(1.0 + sq, 1.0 - sq)
		Mode.IDLE:
			bob = (sin(t * 3.0) * 0.5 + 0.5) * 4.0
			var sq2 := 0.03 * sin(t * 3.0)
			scl = Vector2(1.0 + sq2, 1.0 - sq2)
		Mode.FALL:
			k = clampf(dead_t / 0.85, 0.0, 1.0)
			scl = Vector2.ONE * (1.0 - 0.82 * k * k)
			rot = k * 6.0
			off = dir * 46.0 * sqrt(k)
			alpha = 1.0 - pow(k, 4.0)
		Mode.SPLAT:
			k = clampf(dead_t / 0.2, 0.0, 1.0)
			scl = Vector2(1.0 + 0.55 * k, 1.0 - 0.45 * k)
		Mode.LEAP:
			rot = t * 16.0
			scl = Vector2(1.25, 1.25)
		Mode.VICTORY:
			bob = absf(sin(t * 7.0)) * 26.0
			var sq3 := 0.08 * cos(t * 14.0)
			scl = Vector2(1.0 + sq3, 1.0 - sq3)

	if flicker and fposmod(t, 0.16) < 0.08:
		alpha *= 0.35
	# Ground shadow.
	if mode != Mode.FALL and mode != Mode.LEAP:
		draw_set_transform(Vector2(0, R + 6.0), 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, R * (1.0 - bob / 30.0), Color(0.12, 0.05, 0.3, 0.22))
	if mode == Mode.SPLAT:
		draw_set_transform(Vector2(0, R * 0.6), 0.0, Vector2(1.0, 0.5))
		for i in 7:
			var a := TAU * i / 7.0 + 0.4
			draw_circle(Vector2(cos(a), sin(a)) * (R + 18.0 * k), 9.0 * k, body)
		draw_circle(Vector2.ZERO, (R + 10.0) * k, body)

	draw_set_transform_matrix(Transform2D(rot, scl, 0.0, off + Vector2(0, -bob)))
	_draw_scarf_tail(alpha, phase)
	_draw_feet(alpha, phase)
	# Body: an ink drop.
	draw_colored_polygon(Shapes.drop(Vector2(0, 4), R + 3.5), Color(body_dark, alpha))
	draw_colored_polygon(Shapes.drop(Vector2(0, 4), R), Color(body, alpha))
	draw_circle(Vector2(-10, -7), 6.5, Color(1, 1, 1, 0.45 * alpha))
	draw_circle(Vector2(-3, -24), 3.0, Color(1, 1, 1, 0.35 * alpha))
	# Scarf band.
	draw_arc(Vector2(0, -8), R + 2.0, deg_to_rad(28), deg_to_rad(152), 20, Color(scarf_dark, alpha), 12.0, true)
	draw_arc(Vector2(0, -9), R + 2.0, deg_to_rad(30), deg_to_rad(150), 20, Color(scarf, alpha), 8.0, true)
	_draw_face(alpha)
	if cap:
		_draw_cap()
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if shielded:
		var pulse := 0.5 + 0.5 * sin(t * 5.0)
		draw_circle(Vector2(0, -6), R + 22.0, Color(0.35, 0.72, 1.0, 0.16 + 0.06 * pulse))
		draw_arc(Vector2(0, -6), R + 22.0, 0.0, TAU, 40, Color(0.55, 0.85, 1.0, 0.85), 3.5, true)
		draw_arc(Vector2(0, -6), R + 16.0, PI * 1.1, PI * 1.45, 10, Color(1, 1, 1, 0.75), 4.0, true)


## The propeller cap: a little striped cap with a spinning propeller on top.
func _draw_cap() -> void:
	var top := Vector2(0, -R * 1.5)
	draw_arc(top + Vector2(0, 10), 19.0, PI, TAU, 16, Color("#2a2350"), 18.0, true)
	draw_arc(top + Vector2(0, 10), 19.0, PI, TAU, 16, Color("#ff7a3d"), 13.0, true)
	draw_arc(top + Vector2(0, 10), 19.0, PI * 1.35, PI * 1.65, 6, Color("#ffc93c"), 13.0, true)
	draw_line(top + Vector2(-23, 11), top + Vector2(23, 11), Color("#2a2350"), 4.0, true)
	draw_line(top + Vector2(0, -2), top + Vector2(0, -17), Color("#2a2350"), 4.0, true)
	var w := absf(cos(t * 30.0))
	draw_line(top + Vector2(-36.0 * w, -18), top + Vector2(36.0 * w, -18), Color("#2a2350"), 7.0, true)
	draw_line(top + Vector2(-34.0 * w, -18), top + Vector2(34.0 * w, -18), Color("#ffc93c"), 4.0, true)
	draw_circle(top + Vector2(0, -18), 5.0, Color("#ff7a3d"))


func _draw_scarf_tail(alpha: float, phase: float) -> void:
	var back := (-_look + Vector2(0.9, 0.25)).normalized()
	var side := Vector2(-back.y, back.x)
	var pts := PackedVector2Array()
	var base := Vector2(R * 0.72, 12.0)
	for i in 6:
		var f := float(i) / 5.0
		pts.append(base + back * 34.0 * f + side * sin(phase * 0.9 - i * 1.1) * 5.0 * f)
	draw_polyline(pts, Color(scarf_dark, alpha), 11.0, true)
	draw_polyline(pts, Color(scarf, alpha), 7.0, true)


func _draw_feet(alpha: float, phase: float) -> void:
	var step := sin(phase) * 3.5 if mode == Mode.RUN else 0.0
	draw_colored_polygon(Shapes.ellipse(Vector2(-10, R + 2.0 + step), 8.0, 5.5, 12), Color(body_dark, alpha))
	draw_colored_polygon(Shapes.ellipse(Vector2(10, R + 2.0 - step), 8.0, 5.5, 12), Color(body_dark, alpha))


func _draw_face(alpha: float) -> void:
	var eye_l := Vector2(-9, -2)
	var eye_r := Vector2(9, -2)
	var dark := Color(EYE_DARK, alpha)
	if mode == Mode.SPLAT:
		for e in [eye_l, eye_r]:
			var c: Vector2 = e
			draw_line(c + Vector2(-5, -5), c + Vector2(5, 5), dark, 3.5, true)
			draw_line(c + Vector2(-5, 5), c + Vector2(5, -5), dark, 3.5, true)
		draw_arc(Vector2(0, 13), 5.0, deg_to_rad(200), deg_to_rad(340), 10, dark, 3.0, true)
		return
	if cheer_t > 0.0:
		for e in [eye_l, eye_r]:
			var c2: Vector2 = e
			draw_arc(c2 + Vector2(0, 3), 6.0, deg_to_rad(200), deg_to_rad(340), 10, dark, 3.5, true)
		draw_circle(Vector2(0, 11), 6.0, dark)
		draw_circle(Vector2(0, 13), 3.5, Color(scarf, alpha))
		return
	var blink := fposmod(t, 3.4) < 0.12 and mode != Mode.FALL
	var wide := 1.25 if mode == Mode.FALL else 1.0
	for e in [eye_l, eye_r]:
		var c3: Vector2 = e
		if blink:
			draw_line(c3 + Vector2(-6, 0), c3 + Vector2(6, 0), dark, 3.0, true)
			continue
		draw_colored_polygon(Shapes.ellipse(c3, 7.5 * wide, 9.0 * wide, 16), Color(1, 1, 1, alpha))
		var pupil := 2.4 if mode == Mode.FALL else 4.0
		draw_circle(c3 + _look * 2.6, pupil, dark)
		draw_circle(c3 + _look * 2.6 + Vector2(-1.4, -1.6), 1.3, Color(1, 1, 1, alpha))
	if mode == Mode.FALL:
		draw_circle(Vector2(0, 12), 4.5, dark)
	else:
		draw_arc(Vector2(0, 7), 5.5, deg_to_rad(25), deg_to_rad(155), 10, dark, 3.0, true)
