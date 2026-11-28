class_name LevelButton
extends Button
## A level bubble on the level map: number, stars earned, lock, or a boss face.

var number := 1
var stars := 0
var locked := false
var boss := false
var tint := Color("#2f6fe4")
var current := false
var _t := 0.0
var _shake := 0.0


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	for key in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(key, StyleBoxEmpty.new())
	custom_minimum_size = Vector2(108, 128)
	button_down.connect(func() -> void: scale = Vector2(0.92, 0.92))
	button_up.connect(func() -> void: scale = Vector2.ONE)
	resized.connect(func() -> void: pivot_offset = size * 0.5)


func nope() -> void:
	_shake = 0.4


func _process(delta: float) -> void:
	_t += delta
	_shake = maxf(0.0, _shake - delta)
	queue_redraw()


func _draw() -> void:
	var c := Vector2(size.x * 0.5 + sin(_t * 50.0) * 8.0 * _shake, 52.0)
	var r := 46.0 if boss else 40.0
	if current:
		var pulse := 0.5 + 0.5 * sin(_t * 4.0)
		draw_circle(c, r + 10.0 + 4.0 * pulse, Color(UiKit.GOLD, 0.5))
	draw_circle(c + Vector2(0, 5), r + 4.0, Color(UiKit.INK_DARK, 0.35))
	draw_circle(c, r + 4.0, UiKit.INK_DARK)
	var base := Color(0.62, 0.6, 0.7) if locked else (Color("#8a1f4c") if boss else tint)
	draw_circle(c, r, base)
	draw_circle(c + Vector2(-r * 0.3, -r * 0.35), r * 0.25, Color(1, 1, 1, 0.3))
	var font := UiKit.font(900)
	if locked:
		draw_rect(Rect2(c + Vector2(-13, -4), Vector2(26, 20)), UiKit.INK_DARK)
		draw_arc(c + Vector2(0, -4), 9.0, PI, TAU, 12, UiKit.INK_DARK, 5.0, true)
	elif boss:
		for sx in [-1.0, 1.0]:
			var e := c + Vector2(sx * 14.0, -8.0)
			draw_circle(e, 9.0, Color.WHITE)
			draw_circle(e + Vector2(0, 2), 4.0, UiKit.INK_DARK)
			draw_line(e + Vector2(-11 * sx, -13), e + Vector2(8 * sx, -8), UiKit.INK_DARK, 4.0, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-16, -r + 4), c + Vector2(-20, -r - 14),
			c + Vector2(-6, -r - 4), c + Vector2(0, -r - 18), c + Vector2(6, -r - 4), c + Vector2(20, -r - 14),
			c + Vector2(16, -r + 4)]), UiKit.GOLD)
		draw_string_outline(font, c + Vector2(-40, 30), str(number), HORIZONTAL_ALIGNMENT_CENTER, 80, 24, 6, UiKit.INK_DARK)
		draw_string(font, c + Vector2(-40, 30), str(number), HORIZONTAL_ALIGNMENT_CENTER, 80, 24, Color.WHITE)
	else:
		draw_string_outline(font, c + Vector2(-40, 15), str(number), HORIZONTAL_ALIGNMENT_CENTER, 80, 40, 8, UiKit.INK_DARK)
		draw_string(font, c + Vector2(-40, 15), str(number), HORIZONTAL_ALIGNMENT_CENTER, 80, 40, Color.WHITE)
	if not locked:
		for i in 3:
			var sc := c + Vector2((i - 1) * 26.0, r + 20.0 - (4.0 if i == 1 else 0.0))
			_star(sc, 12.0, UiKit.INK_DARK)
			_star(sc, 8.5, UiKit.GOLD if i < stars else Color(1, 1, 1, 0.5))


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI * 0.5 + PI * k / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.48))
	draw_colored_polygon(pts, col)
