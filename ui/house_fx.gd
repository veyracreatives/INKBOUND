class_name HouseFx
extends RefCounted
## Little animations on top of a world house: glowing windows, chimney smoke, embers,
## pulsing lava, water ripples, butterflies and sparkles. The spots come from Blender
## (the "fx" list of each house in houses.json, in sprite pixels).


## origin: screen position of the sprite's top-left; s: sprite scale; lights: 0..1.
static func draw(ci: CanvasItem, fx: Array, origin: Vector2, s: float, t: float, lights: float) -> void:
	for i in fx.size():
		var e: Dictionary = fx[i]
		var p := origin + HouseArt.v2(e["p"]) * s
		var col := Color(String(e.get("color", "#ffffff")))
		var r := float(e.get("r", 0.0)) * s
		var ph := float(i) * 1.37
		match String(e["kind"]):
			"light":
				if lights > 0.0:
					var flick := 0.8 + 0.2 * sin(t * 7.0 + ph) * sin(t * 2.3 + ph * 2.0)
					UiKit.draw_glow(ci, p, maxf(r, 6.0) * 3.2, Color(col.lightened(0.3), 0.5 * flick * lights))
			"lava":
				var pulse := 0.5 + 0.5 * sin(t * 2.2 + ph)
				UiKit.draw_glow(ci, p, maxf(r, 8.0) * (2.4 + 0.5 * pulse), Color(1.0, 0.55, 0.15, 0.25 + 0.25 * pulse))
			"smoke":
				_smoke(ci, p, s, t, col)
			"embers":
				_embers(ci, p, s, t, ph)
			"ripple":
				_ripple(ci, p, s, t, ph)
			"butterfly":
				_butterfly(ci, p, s, t, ph, col)
			"sparkle":
				_sparkle(ci, p, s, t, ph, col)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _smoke(ci: CanvasItem, p: Vector2, s: float, t: float, col: Color) -> void:
	var n := 5
	for k in n:
		var f := fposmod(t * 0.28 + float(k) / n, 1.0)
		var c := p + Vector2(sin(f * 5.0 + k) * 10.0 + f * 40.0, -f * 230.0) * s
		var rad := (14.0 + 30.0 * f) * s
		var a := sin(f * PI) * 0.9
		ci.draw_circle(c, rad + 3.0 * s, Color(UiKit.INK_DARK, 0.5 * a))
		ci.draw_circle(c, rad, Color(col, a))


static func _embers(ci: CanvasItem, p: Vector2, s: float, t: float, ph: float) -> void:
	for k in 7:
		var f := fposmod(t * 0.45 + k * 0.143, 1.0)
		var c := p + Vector2(sin(f * 9.0 + k * 2.0 + ph) * 22.0, -f * 180.0) * s
		var a := 1.0 - f
		UiKit.draw_glow(ci, c, 12.0 * s, Color(1.0, 0.6, 0.2, 0.7 * a))
		ci.draw_circle(c, 3.0 * s, Color(1.0, 0.85, 0.4, a))


static func _ripple(ci: CanvasItem, p: Vector2, s: float, t: float, ph: float) -> void:
	for k in 2:
		var f := fposmod(t * 0.5 + k * 0.5 + ph * 0.1, 1.0)
		ci.draw_set_transform(p, 0.0, Vector2(1.0, 0.36))
		ci.draw_arc(Vector2.ZERO, (14.0 + 46.0 * f) * s, 0.0, TAU, 28, Color(1, 1, 1, 0.75 * (1.0 - f)), 3.0 * s, true)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _butterfly(ci: CanvasItem, p: Vector2, s: float, t: float, ph: float, col: Color) -> void:
	var c := p + Vector2(cos(t * 0.8 + ph) * 60.0, sin(t * 1.6 + ph) * 22.0 - 30.0 - absf(sin(t * 0.5 + ph)) * 30.0) * s
	var flap := absf(sin(t * 15.0 + ph))
	var face := signf(-sin(t * 0.8 + ph))
	for side in [-1.0, 1.0]:
		ci.draw_set_transform(c + Vector2(side * 7.0 * flap, 0) * s, 0.0, Vector2(maxf(flap, 0.15) * face, 1.0))
		ci.draw_circle(Vector2(side * 4.0, -3.0) * s, 9.0 * s, UiKit.INK_DARK)
		ci.draw_circle(Vector2(side * 4.0, -3.0) * s, 7.0 * s, col)
		ci.draw_circle(Vector2(side * 3.0, 6.0) * s, 5.0 * s, col.darkened(0.15))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	ci.draw_line(c + Vector2(0, -6) * s, c + Vector2(0, 7) * s, UiKit.INK_DARK, 3.0 * s, true)


static func _sparkle(ci: CanvasItem, p: Vector2, s: float, t: float, ph: float, col: Color) -> void:
	var k := pow(maxf(0.0, sin(t * 2.4 + ph)), 3.0)
	if k <= 0.02:
		return
	var r := 22.0 * s * k
	if r < 2.0:
		return
	UiKit.draw_glow(ci, p, r * 2.2, Color(col, 0.5 * k))
	var pts := PackedVector2Array()
	for i in 8:
		var a := t * 0.8 + PI * i / 4.0
		pts.append(p + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.25))
	ci.draw_colored_polygon(pts, Color(1, 1, 1, k))
