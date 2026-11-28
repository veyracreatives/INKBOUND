class_name MeterBar
extends Control
## Rounded progress bar (level progress with a goal flag, or boss health).

var value := 0.0
var fill := Color("#ffc93c")
var show_flag := false
var _shown := 0.0
var _bg := StyleBoxFlat.new()
var _fg := StyleBoxFlat.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.bg_color = Color(UiKit.INK_DARK, 0.6)
	_bg.set_corner_radius_all(14)
	_bg.set_border_width_all(4)
	_bg.border_color = UiKit.INK_DARK
	_bg.anti_aliasing = true
	_fg.anti_aliasing = true


func _process(delta: float) -> void:
	_shown = lerpf(_shown, value, 1.0 - exp(-8.0 * delta))
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(_bg, r)
	var inner := r.grow(-5)
	var w := inner.size.x * clampf(_shown, 0.0, 1.0)
	if w > 6.0:
		_fg.bg_color = fill
		_fg.set_corner_radius_all(int(minf(inner.size.y * 0.5, w * 0.5)))
		draw_style_box(_fg, Rect2(inner.position, Vector2(w, inner.size.y)))
		if w > 16.0:
			draw_rect(Rect2(inner.position + Vector2(8, 3), Vector2(w - 16.0, 3)), Color(1, 1, 1, 0.35))
	if show_flag:
		var x := r.end.x + 10.0
		draw_line(Vector2(x, -12.0), Vector2(x, size.y + 4.0), UiKit.INK_DARK, 4.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(x, -12.0), Vector2(x + 26.0, -4.0), Vector2(x, 4.0)]), UiKit.GOLD)
