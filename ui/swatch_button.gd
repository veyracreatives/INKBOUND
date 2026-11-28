class_name SwatchButton
extends Button
## A round colour swatch for the scarf picker.

var swatch := Color.WHITE
var selected := false


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	for key in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(key, StyleBoxEmpty.new())
	custom_minimum_size = Vector2(120, 120)


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 6.0
	if selected:
		draw_circle(c, r, UiKit.INK_DARK)
		draw_circle(c, r - 6.0, Color.WHITE)
	draw_circle(c, r - 12.0, UiKit.INK_DARK)
	draw_circle(c, r - 18.0, swatch)
	draw_circle(c + Vector2(-r * 0.25, -r * 0.28), r * 0.14, Color(1, 1, 1, 0.6))
