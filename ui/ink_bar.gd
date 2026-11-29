class_name InkBar
extends Control
## The ink meter: a droplet icon and a rounded bar that pulses red when low.

var value := 1.0
var _shown := 1.0
var _t := 0.0
var _shake := 0.0
var _bg := StyleBoxFlat.new()
var _fill := StyleBoxFlat.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.bg_color = Color(UiKit.INK_DARK, 0.55)
	_bg.set_corner_radius_all(16)
	_bg.set_border_width_all(4)
	_bg.border_color = UiKit.INK_DARK
	_bg.anti_aliasing = true
	_fill.anti_aliasing = true


func shake() -> void:
	_shake = 0.45


func _process(delta: float) -> void:
	_t += delta
	_shake = maxf(0.0, _shake - delta)
	_shown = lerpf(_shown, value, 1.0 - exp(-12.0 * delta))
	queue_redraw()


func _draw() -> void:
	var h := size.y
	var jitter := Vector2(sin(_t * 60.0) * 6.0 * _shake, 0)
	var bar := Rect2(Vector2(50, h * 0.2) + jitter, Vector2(size.x - 54, h * 0.6))
	draw_style_box(_bg, bar)
	var inner := bar.grow(-6)
	var w := inner.size.x * clampf(_shown, 0.0, 1.0)
	if w > 4.0:
		# Same color as the road being drawn (the equipped shop track).
		var base_col := Shop.color(Save.equipped_id("track"), _t * 0.3)
		var col := base_col
		if _shown < 0.2:
			col = base_col.lerp(Color("#ff4d6d"), 0.5 + 0.5 * sin(_t * 10.0))
		_fill.bg_color = col
		_fill.set_corner_radius_all(int(minf(inner.size.y * 0.5, w * 0.5)))
		draw_style_box(_fill, Rect2(inner.position, Vector2(w, inner.size.y)))
		if w > 16.0:
			draw_rect(Rect2(inner.position + Vector2(8, 3), Vector2(w - 16.0, 4)), Color(1, 1, 1, 0.35))
	var c := Vector2(24, h * 0.56) + jitter
	draw_colored_polygon(Shapes.drop(c, 17.0), UiKit.INK_DARK)
	draw_colored_polygon(Shapes.drop(c, 12.5), Color("#49c6ff"))
	draw_circle(c + Vector2(-4, -2), 3.5, Color(1, 1, 1, 0.85))
