class_name HeartsUI
extends Control
## Inky's hearts during boss fights.

var count := 3
var max_count := 3
var _pulse := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_count(n: int) -> void:
	if n < count:
		_pulse = 0.6
	count = n


func _process(delta: float) -> void:
	_pulse = maxf(0.0, _pulse - delta)
	queue_redraw()


func _draw() -> void:
	for i in max_count:
		var c := Vector2(24.0 + i * 50.0, size.y * 0.5)
		var full := i < count
		var s := 1.0
		if i == count and _pulse > 0.0:
			s = 1.0 + 0.5 * sin(_pulse / 0.6 * PI)
		_heart(c, 19.0 * s, UiKit.INK_DARK)
		_heart(c, 14.0 * s, Color("#ff4d6d") if full else Color(1, 1, 1, 0.35))


func _heart(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 28:
		var t := TAU * k / 28.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(c + Vector2(x, y) * (r / 16.0))
	draw_colored_polygon(pts, col)
