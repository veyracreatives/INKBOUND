class_name RoundIconButton
extends Button
## Round cream button with a drawn icon, matching the leaderboard trophy button.
## icon_kind: "gear" (settings).

var icon_kind := "gear"
var t := 0.0


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	for key in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(key, StyleBoxEmpty.new())
	button_down.connect(func() -> void: create_tween().tween_property(self, "scale", Vector2(0.9, 0.9), 0.07))
	button_up.connect(func() -> void:
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	draw_circle(c + Vector2(0, 4), r - 2.0, Color(0.16, 0.12, 0.3, 0.18))
	draw_circle(c, r - 2.0, UiKit.INK_DARK)
	draw_circle(c, r - 7.0, Color("#fffaf0"))
	if icon_kind == "gear":
		var s := r * 0.42
		var spin := sin(t * 0.8) * 0.15
		for k in 8:
			var a := TAU * k / 8.0 + spin
			var d := Vector2(cos(a), sin(a))
			draw_line(c + d * s * 0.6, c + d * s * 1.08, UiKit.INK_DARK, s * 0.44, false)
		draw_circle(c, s * 0.8, UiKit.INK_DARK)
		draw_circle(c, s * 0.34, Color("#fffaf0"))
