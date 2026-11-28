class_name SkyView
extends Control
## A soft sky gradient with drifting clouds, used behind the world and house screens.

var top := Color("#bfe8ff")
var bottom := Color("#e9d4ff")
var _clouds: Array[Vector3] = []
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 9:
		_clouds.append(Vector3(rng.randf_range(0.0, 900.0), rng.randf_range(0.05, 0.95), rng.randf_range(0.6, 1.4)))


func set_colors(a: Color, b: Color) -> void:
	top = a
	bottom = b


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var s := size
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
		PackedColorArray([top, top, bottom, bottom]))
	for c in _clouds:
		var x := fposmod(c.x + _t * 7.0 * c.z, s.x + 360.0) - 180.0
		var p := Vector2(x, c.y * s.y)
		var col := Color(1, 1, 1, 0.42)
		draw_circle(p, 46.0 * c.z, col)
		draw_circle(p + Vector2(-50, 12) * c.z, 32.0 * c.z, col)
		draw_circle(p + Vector2(50, 10) * c.z, 36.0 * c.z, col)
		draw_circle(p + Vector2(18, -24) * c.z, 30.0 * c.z, col)
