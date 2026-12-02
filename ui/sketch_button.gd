class_name SketchButton
extends Button
## A pencil-sketched pill button with a small doodled icon ("brush" or "gear"), like the
## secondary buttons drawn in a sketchbook.

var icon_kind := "brush"
var _t := 0.0


func _ready() -> void:
	button_down.connect(func() -> void: Music.sfx("tap", randf_range(0.95, 1.08), -4.0))
	focus_mode = Control.FOCUS_NONE
	for key in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(1.0, 0.98, 0.93, 0.6)
		fill.set_corner_radius_all(48)
		fill.anti_aliasing = true
		fill.expand_margin_left = -6
		fill.expand_margin_right = -6
		fill.expand_margin_top = -6
		fill.expand_margin_bottom = -6
		fill.content_margin_left = 64
		add_theme_stylebox_override(key, fill)
	add_theme_font_override("font", UiKit.font(900))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(key, UiKit.INK_DARK)
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	button_down.connect(func() -> void:
		create_tween().tween_property(self, "scale", Vector2(0.94, 0.94), 0.08)
		Save.vibrate(12))
	button_up.connect(func() -> void:
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


func _process(delta: float) -> void:
	_t += delta


func _draw() -> void:
	var r := Rect2(Vector2(6, 6), size - Vector2(12, 12))
	# Two slightly different pencil loops for a hand-drawn outline.
	for pass_i in 2:
		var pts := PackedVector2Array()
		var rad := r.size.y * 0.5
		var seg := 56
		for k in seg + 1:
			var u := float(k) / seg
			var p := _pill_point(r, rad, u)
			var wob := sin(u * TAU * 3.0 + pass_i * 2.0) * 1.6 + sin(u * TAU * 7.0 + pass_i) * 0.8
			var c := r.get_center()
			p += (p - c).normalized() * (wob + pass_i * 1.5)
			pts.append(p)
		draw_polyline(pts, Color(UiKit.INK_DARK, 0.9 if pass_i == 0 else 0.45), 4.0 if pass_i == 0 else 2.5, true)
	var ic := Vector2(r.position.x + 52.0, r.get_center().y)
	if icon_kind == "gear":
		_gear(ic, 20.0)
	elif icon_kind == "bag":
		_bag(ic, 21.0)
	elif icon_kind == "box":
		_box(ic, 21.0)
	elif icon_kind == "hero":
		_hero(ic, 21.0)
	else:
		_brush(ic, 22.0)


## A little character face (the heroes button).
func _hero(c: Vector2, s: float) -> void:
	draw_colored_polygon(Shapes.drop(c + Vector2(0, s * 0.15), s * 0.85), UiKit.INK_DARK)
	draw_colored_polygon(Shapes.drop(c + Vector2(0, s * 0.15), s * 0.68), Color("#ff6a2a"))
	for sx in [-1.0, 1.0]:
		draw_circle(c + Vector2(sx * s * 0.27, s * 0.1), s * 0.17, Color.WHITE)
		draw_circle(c + Vector2(sx * s * 0.27, s * 0.13), s * 0.09, UiKit.INK_DARK)


func _pill_point(r: Rect2, rad: float, u: float) -> Vector2:
	var straight := r.size.x - rad * 2.0
	var perim := straight * 2.0 + TAU * rad
	var d := u * perim
	var tl := r.position + Vector2(rad, 0)
	if d < straight:
		return tl + Vector2(d, 0)
	d -= straight
	if d < PI * rad:
		var a := -PI * 0.5 + d / rad
		return r.position + Vector2(r.size.x - rad, rad) + Vector2(cos(a), sin(a)) * rad
	d -= PI * rad
	if d < straight:
		return r.position + Vector2(r.size.x - rad - d, r.size.y)
	d -= straight
	var a2 := PI * 0.5 + d / rad
	return r.position + Vector2(rad, rad) + Vector2(cos(a2), sin(a2)) * rad


func _brush(c: Vector2, s: float) -> void:
	var a := c + Vector2(s * 0.75, -s * 0.75)
	var b := c + Vector2(-s * 0.2, s * 0.2)
	draw_line(a, b, UiKit.INK_DARK, s * 0.32, true)
	draw_circle(a, s * 0.16, UiKit.INK_DARK)
	var tip := PackedVector2Array([b + Vector2(-s * 0.2, -s * 0.2), b + Vector2(s * 0.2, s * 0.2),
		c + Vector2(-s * 0.85, s * 0.85)])
	draw_colored_polygon(tip, UiKit.INK_DARK)


func _gear(c: Vector2, s: float) -> void:
	for k in 8:
		var a := TAU * k / 8.0 + 0.2
		var d := Vector2(cos(a), sin(a))
		draw_line(c + d * s * 0.6, c + d * s * 1.02, UiKit.INK_DARK, s * 0.42, false)
	draw_circle(c, s * 0.78, UiKit.INK_DARK)
	draw_circle(c, s * 0.32, Color(1.0, 0.97, 0.9))


## Shopping bag: a tote with two handles and a little star.
func _bag(c: Vector2, s: float) -> void:
	var body := PackedVector2Array([c + Vector2(-s * 0.72, -s * 0.3), c + Vector2(s * 0.72, -s * 0.3),
		c + Vector2(s * 0.92, s * 0.9), c + Vector2(-s * 0.92, s * 0.9)])
	draw_colored_polygon(body, UiKit.INK_DARK)
	for side in [-1.0, 1.0]:
		draw_arc(c + Vector2(side * s * 0.3, -s * 0.3), s * 0.28, PI * 1.05, TAU * 0.975, 10, UiKit.INK_DARK, s * 0.14, true)
	UiKit.draw_star(self, c + Vector2(0, s * 0.32), s * 0.34, Color(1.0, 0.97, 0.9))


## Treasure box (inventory).
func _box(c: Vector2, s: float) -> void:
	var lid := Rect2(c + Vector2(-s * 0.9, -s * 0.7), Vector2(s * 1.8, s * 0.55))
	var base_r := Rect2(c + Vector2(-s * 0.82, -s * 0.12), Vector2(s * 1.64, s * 0.95))
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiKit.INK_DARK
	sb.set_corner_radius_all(int(s * 0.16))
	draw_style_box(sb, lid)
	draw_style_box(sb, base_r)
	draw_rect(Rect2(c + Vector2(-s * 0.16, -s * 0.3), Vector2(s * 0.32, s * 0.42)), Color(1.0, 0.97, 0.9))
