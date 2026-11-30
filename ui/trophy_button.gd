class_name TrophyButton
extends Button
## Round button with a gold trophy; opens the leaderboards from the menu.

var t := 0.0


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	button_down.connect(func() -> void: Music.sfx("tap", randf_range(0.95, 1.08), -4.0))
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
	var s := r * 0.5
	var gold := UiKit.GOLD
	var dark := Color("#c98a12")
	var o := c + Vector2(0, -s * 0.15)
	# Handles, cup, stem and base.
	for side in [-1.0, 1.0]:
		draw_arc(o + Vector2(side * s * 0.62, -s * 0.28), s * 0.36, PI * 0.5 - side * PI * 0.5 - 1.3 * side, PI * 0.5 - side * PI * 0.5 + 1.3 * side,
			12, UiKit.INK_DARK, s * 0.26, true)
		draw_arc(o + Vector2(side * s * 0.62, -s * 0.28), s * 0.36, PI * 0.5 - side * PI * 0.5 - 1.3 * side, PI * 0.5 - side * PI * 0.5 + 1.3 * side,
			12, gold, s * 0.12, true)
	var cup := PackedVector2Array()
	cup.append(o + Vector2(-s * 0.72, -s * 0.72))
	cup.append(o + Vector2(s * 0.72, -s * 0.72))
	for i in 13:
		var a := lerpf(0.0, PI, i / 12.0)
		cup.append(o + Vector2(cos(a) * s * 0.72, -s * 0.2 + sin(a) * s * 0.62))
	var ring := cup.duplicate()
	ring.append(cup[0])
	draw_colored_polygon(cup, gold)
	draw_polyline(ring, UiKit.INK_DARK, 4.0, true)
	draw_rect(Rect2(o + Vector2(-s * 0.13, s * 0.4), Vector2(s * 0.26, s * 0.32)), dark)
	var base := Rect2(o + Vector2(-s * 0.5, s * 0.7), Vector2(s, s * 0.3))
	draw_rect(base, gold)
	draw_rect(base, UiKit.INK_DARK, false, 4.0)
	# A star that twinkles on the cup.
	var k := 0.75 + 0.25 * sin(t * 3.0)
	UiKit.draw_star(self, o + Vector2(0, -s * 0.25), s * 0.3 * k, Color.WHITE)
	draw_circle(o + Vector2(-s * 0.42, -s * 0.5), s * 0.08, Color(1, 1, 1, 0.8))
