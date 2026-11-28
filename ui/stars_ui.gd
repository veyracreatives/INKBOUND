class_name StarsUI
extends Control
## Three stars that pop in one by one on the level-complete screen.

var stars := 0
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func play(n: int) -> void:
	stars = n
	_t = 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	for i in 3:
		var big := i == 1
		var c := Vector2(size.x * 0.5 + (i - 1) * 120.0, size.y * 0.5 + (-14.0 if big else 8.0))
		var r := 56.0 if big else 46.0
		var k := clampf((_t - 0.25 - i * 0.35) / 0.3, 0.0, 1.0)
		var s := 1.0 + 0.35 * sin(k * PI) if k < 1.0 else 1.0
		if k <= 0.0:
			s = 0.0
		var earned := i < stars
		_star(c, r * maxf(s, 0.001) + 7.0, UiKit.INK_DARK, -0.1 + i * 0.1)
		_star(c, r * maxf(s, 0.001), UiKit.GOLD if earned else Color(1, 1, 1, 0.45), -0.1 + i * 0.1)
		if earned and k >= 1.0:
			_star(c + Vector2(-r * 0.15, -r * 0.2), r * 0.3, Color(1, 1, 1, 0.5), 0.0)


func _star(c: Vector2, r: float, col: Color, rot: float) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := rot - PI * 0.5 + PI * k / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.48))
	draw_colored_polygon(pts, col)
